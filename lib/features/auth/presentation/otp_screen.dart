import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:allo_service_pro/core/navigation/client_shell.dart';
import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/auth/application/email_otp_service.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/auth/application/verification_sync_service.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/primary_action_button.dart';

import 'language_screen.dart';

/// Email-OTP verification screen — the second authentication factor.
///
/// A 6-digit code is issued by [EmailOtpService] and "delivered" to the
/// user's e-mail address (simulated locally in demo mode — the code is
/// surfaced in the demo banner below). Entering the correct code within
/// its validity window completes the sign-up flow.
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.email,
    this.createUserOnSend = true,
    this.pendingPassword,
    this.codeAlreadySent = false,
  });

  /// True when the caller has just sent the code: sending a second one here
  /// would be refused by the provider's rate limiter.
  final bool codeAlreadySent;

  /// Destination e-mail address the OTP was sent to.
  final String email;

  /// Whether an UNKNOWN address may be provisioned server-side by the send
  /// (`shouldCreateUser`). Registration flows keep the default (`true`); the
  /// LOGIN flow (Phase 3T) passes `false` — signing in must never silently
  /// create a brand-new account, and every later dispatch from this screen
  /// (resend) mirrors the intent of the original.
  final bool createUserOnSend;

  /// Password chosen at registration, persisted to Supabase AFTER the OTP
  /// handshake succeeds (while the verifyOTP session is still valid).
  /// Null for login-OTP flows where no new password is being set.
  final String? pendingPassword;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

/// Outcome of one code-issuance attempt on the OTP screen.
///
/// The issuance lock makes "a send is already running" a first-class result
/// instead of a fake delivery failure: a concurrent request must be IGNORED,
/// never reported as "e-mail unavailable" and never allowed to burn the code
/// the user is holding.
enum _OtpIssue {
  /// A brand-new code was issued (the previous one is now invalid).
  issued,

  /// A still-valid pending code was ADOPTED untouched (nothing was sent).
  reused,

  /// Another issuance owned the lock (or the flow already completed): no-op.
  skipped,

  /// No code could be delivered in this build (release without a provider).
  unavailable,
}

class _OtpScreenState extends State<OtpScreen> {
  static const _codeLength = EmailOtpService.codeLength;

  /// Cooldown applied to "Resend OTP": the button stays disabled (and shows a
  /// live countdown) for this many seconds after a send / resend, throttling
  /// accidental spamming of the delivery channel.
  static const int _resendCooldownSeconds = 10;

  final _controllers =
      List.generate(_codeLength, (_) => TextEditingController());
  final _focusNodes = List.generate(_codeLength, (_) => FocusNode());

  int _cooldownLeft = 0;
  Timer? _cooldownTimer;
  String? _demoCode;

  /// True when the credential record could not be unlocked after a valid
  /// OTP (missing/corrupt session data). The screen then shows a secure
  /// error state and blocks any navigation past this point.
  bool _credentialUnlockFailed = false;

  /// True when no OTP could be delivered (release build: the demo channel is
  /// compiled out and no SMTP provider is wired). The screen then explains the
  /// situation instead of silently waiting for a code that never arrives.
  bool _deliveryUnavailable = false;

  /// True when the LAST dispatch failed on the TRANSPORT layer (offline /
  /// DNS / timeout) rather than on the delivery channel — the banner tells
  /// the user to check connectivity and retry instead of declaring the
  /// verification channel unavailable (CodeRabbit).
  bool _deliveryNetworkError = false;

  /// True when the LAST dispatch was refused by the provider's RATE LIMITER
  /// (HTTP 429 — Phase 3T). A throttle is not a configuration problem: the
  /// banner and the resend snackbar ask the user to try again later, never
  /// "no e-mail service configured".
  bool _deliveryRateLimited = false;

  /// SINGLE-FLIGHT ISSUANCE LOCK.
  ///
  /// A send is not re-entrant: two overlapping requests for the same address
  /// end with only the LAST code valid, silently invalidating the one the user
  /// may already hold (in their inbox, in the demo banner, or issued one
  /// screen earlier by a resumable registration). The lock turns any second,
  /// concurrent request into a no-op ([_OtpIssue.skipped]) instead of a code
  /// burn — and it stays correct if the delivery layer ever becomes async.
  bool _issuingOtp = false;

  /// True once a code has been verified: the flow has left this screen, so no
  /// later completion (a queued auto-submit, a stray tap) may issue or verify
  /// anything again.
  bool _completed = false;

  /// SINGLE-FLIGHT VERIFICATION LOCK: the live Supabase path is async, so a
  /// double-tap (or an auto-submit racing a manual tap) must never fire two
  /// `verifyOTP` calls — the second would burn the already-consumed token
  /// server-side and report a false failure.
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    // First send + initial cooldown arm: both write state that the very first
    // build already reads, so they use the non-notifying path (calling
    // setState during the element's initial build is needless churn).
    //
    // The first send is NOT forced: a still-valid code for this address (a
    // resumed registration, a re-mounted screen after a hot reload, a
    // duplicated navigation) is ADOPTED as-is. Forcing it here is exactly the
    // bug that made a freshly delivered code unusable one frame later.
    unawaited(_initialIssue());
  }

  /// FIRST-ISSUE SEQUENCE (CodeRabbit): the cooldown used to be armed
  /// unconditionally in [initState], so a FAILED first delivery (no channel,
  /// bad address) disabled "Resend" for 10 full seconds while the screen was
  /// already in the "unavailable" state — punishing the user for a failure
  /// they did not cause. The cooldown now starts ONLY when a code was
  /// actually issued or adopted.
  Future<void> _initialIssue() async {
    if (widget.codeAlreadySent && SupabaseAuthService.isConfigured) {
      _startCooldown(notify: false);
      return;
    }
    final outcome = await _issueCode(notify: false);
    // LIVE STATE REFRESH (CodeRabbit): the very first issuance completes
    // asynchronously (Supabase / demo channel), so the non-notifying path above
    // leaves the first frame reading the initial blank values — the demo code
    // and the "unavailable" banner would only appear after an unrelated
    // `setState`. Force ONE explicit rebuild the moment the first code resolves
    // so the UI reflects issuance / adoption / unavailability immediately and
    // deterministically.
    if (!mounted) return;
    // Touching the listeners that build the demo banner & resend button so
    // they re-read `_demoCode` / `_deliveryUnavailable` without an extra notify.
    setState(() {});
    if (outcome == _OtpIssue.issued || outcome == _OtpIssue.reused) {
      _startCooldown(notify: false);
    }
  }

  @override
  void dispose() {
    // Cancelled on unmount so no periodic callback can outlive the screen
    // (a ticking timer holding `setState` would leak the State object).
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  /// Issues (or adopts) the code for [widget.email].
  ///
  /// [force] is the explicit "resend" semantic: a fresh code is issued and the
  /// previous one is burned. WITHOUT it, a still-valid pending code is REUSED
  /// untouched — which is what makes the resumable registration flow safe,
  /// since re-issuing there invalidates the very code the user holds.
  ///
  /// Guarded by [_issuingOtp] (single-flight) and [_completed]: a concurrent or
  /// post-completion call returns [_OtpIssue.skipped] and changes nothing.
  ///
  /// DELIVERY CHANNELS:
  ///   • LIVE (Supabase initialized) → every send is a real
  ///     `auth.signInWithOtp` call; no in-app code is ever surfaced
  ///     (`_demoCode` stays null) and there is no adoptable local pending
  ///     state — the remote rate limiter owns resend throttling.
  ///   • LOCAL (tests / offline demo) → the debug-only [EmailOtpService]
  ///     demo channel, unchanged.
  Future<_OtpIssue> _issueCode({bool notify = true, bool force = false}) async {
    if (_issuingOtp || _completed) return _OtpIssue.skipped;
    _issuingOtp = true;
    try {
      if (SupabaseAuthService.isConfigured) {
        // ── LIVE CHANNEL ──
        // FAILURE TAXONOMY (CodeRabbit): a provider-side OUTCOME means the
        // delivery channel answered (throttled / refused) — a thrown
        // transport error means the NETWORK failed (offline, DNS, timeout)
        // and a retry once connectivity returns can succeed. Never conflated.
        // Phase 3T: the dispatch mirrors THIS screen's intent — a LOGIN OTP
        // (`createUserOnSend: false`) must never create an account, on the
        // first send as much as on a resend — and a 429 maps to its own
        // rate-limited state instead of "channel unavailable".
        OtpSendOutcome outcome = OtpSendOutcome.refused;
        var networkFailure = false;
        try {
          outcome = await SupabaseAuthService.sendOtp(
            widget.email,
            shouldCreateUser: widget.createUserOnSend,
          );
        } catch (e) {
          debugPrint('OtpScreen: live OTP dispatch failed on the transport '
              'layer: $e');
          networkFailure = true;
        }
        final ok = outcome == OtpSendOutcome.sent;
        final rateLimited = outcome == OtpSendOutcome.rateLimited;
        if (!mounted) {
          return ok ? _OtpIssue.issued : _OtpIssue.unavailable;
        }
        void applyLive() {
          _deliveryUnavailable = !ok;
          _deliveryNetworkError = networkFailure && !ok;
          _deliveryRateLimited = rateLimited;
          _demoCode = null; // a remote code must NEVER be surfaced in-app
        }

        if (notify) {
          setState(applyLive);
        } else {
          applyLive();
        }
        return ok ? _OtpIssue.issued : _OtpIssue.unavailable;
      }

      // ── LOCAL DEMO CHANNEL (debug builds & tests) ──
      final bool adopted =
          !force && EmailOtpService.hasPendingOtp(widget.email);
      final bool ok = adopted || EmailOtpService.trySendOtp(widget.email);

      if (mounted) {
        void apply() {
          _deliveryUnavailable = !ok;
          // Per-address lookup: when a code is ADOPTED it is the one to show,
          // and it is not necessarily the last code issued process-wide.
          _demoCode = ok && EmailOtpService.demoMode
              ? EmailOtpService.demoCodeFor(widget.email)
              : null;
        }

        if (notify) {
          setState(apply);
        } else {
          apply();
        }
      }

      if (!ok) return _OtpIssue.unavailable;
      return adopted ? _OtpIssue.reused : _OtpIssue.issued;
    } finally {
      _issuingOtp = false;
    }
  }

  /// The provider accepts one e-mail per minute and per address.
  int get _cooldownSeconds =>
      SupabaseAuthService.isConfigured ? 60 : _resendCooldownSeconds;

  /// Starts (or restarts) the resend cooldown. A single `Timer.periodic`
  /// decrements the counter every second; when it reaches 0 the button is
  /// re-enabled and the timer cancels itself.
  void _startCooldown({bool notify = true}) {
    // LIFECYCLE GUARD (CodeRabbit): starting a cooldown after the widget
    // unmounted (a late _initialIssue completion, a double-tap that raced
    // dispose, etc.) would arm a Timer whose periodic tick calls `setState`
    // on a dead State — a guaranteed leak/crash. Bail out before arming the
    // timer or writing any mutable state.
    if (!mounted) return;
    _cooldownTimer?.cancel();
    if (notify) {
      setState(() => _cooldownLeft = _cooldownSeconds);
    } else {
      _cooldownLeft = _cooldownSeconds;
    }

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownLeft <= 1) {
        timer.cancel();
        setState(() => _cooldownLeft = 0);
      } else {
        setState(() => _cooldownLeft--);
      }
    });
  }

  /// True while the resend action must stay disabled.
  bool get _resendBlocked => _cooldownLeft > 0;

  String get _code => _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    if (value.length > 1) {
      _controllers[index].text = value.substring(value.length - 1);
    }
    if (value.isNotEmpty && index < _codeLength - 1) {
      _focusNodes[index + 1].requestFocus();
    }
    if (_code.length == _codeLength) {
      _verify();
    }
  }

  /// Wipes the code boxes and sends the caret back to the first one.
  ///
  /// Called after every FAILED verification so the next attempt always starts
  /// from a clean slate. Without this, the boxes would stay filled: typing the
  /// next code would make the joined value hit [codeLength] on every keystroke,
  /// firing a premature auto-submit each time and burning the service's attempt
  /// budget with partial codes before the real code could even be completed.
  void _clearCode() {
    for (final c in _controllers) {
      c.clear();
    }
    if (_focusNodes.isNotEmpty) _focusNodes.first.requestFocus();
  }

  Future<void> _resend() async {
    // Guarded here as well as in the UI: a disabled button is not a
    // security boundary, the handler must refuse on its own.
    if (_resendBlocked) return;

    // Explicit resend = FORCE a fresh code (the previous one is burned).
    final outcome = await _issueCode(force: true);
    // A concurrent issuance already owns the channel: this tap is a no-op, so
    // it must not claim a delivery failure nor restart the cooldown.
    if (outcome == _OtpIssue.skipped) return;
    final ok = outcome != _OtpIssue.unavailable;
    // Cooldown restarts on every SUCCESSFUL resend.
    if (ok) _startCooldown();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? tr(context,
                  fr: 'Un nouveau code a été envoyé à votre e-mail.',
                  ar: 'تم إرسال رمز جديد إلى بريدك الإلكتروني.')
              : _deliveryRateLimited
                  ? tr(context,
                      fr: 'Trop de demandes : réessayez dans quelques minutes.',
                      ar: 'طلبات كثيرة: أعد المحاولة بعد بضع دقائق.')
                  : tr(context,
                      fr: "Envoi indisponible : aucun service d'e-mail n'est configuré.",
                      ar: 'الإرسال غير متاح: لم يتم إعداد خدمة البريد الإلكتروني.'),
        ),
      ),
    );
  }

  Future<void> _verify() async {
    // The flow already succeeded and is navigating away: a late auto-submit or
    // a stray tap must not consume a (now absent) token or fire an error
    // snackbar on a screen that is being replaced.
    if (_completed) return;
    // Nothing can be verified on an element that is already gone.
    if (!mounted) return;

    if (_code.length != _codeLength) {
      _showError(tr(context,
          fr: 'Veuillez entrer le code complet.',
          ar: 'المرجو إدخال الرمز كاملاً.'));
      return;
    }
    // SINGLE-FLIGHT: a double-tap must never fire two verifications (the
    // second would burn the consumed token server-side / locally).
    if (_verifying) return;
    _verifying = true;
    final bool ok;
    try {
      if (SupabaseAuthService.isConfigured) {
        // ── LIVE CHANNEL: real Supabase verification ──
        ok = await SupabaseAuthService.verifyOtp(widget.email, _code);
      } else {
        // ── LOCAL DEMO CHANNEL (debug builds & tests) ──
        ok = EmailOtpService.verifyOtp(widget.email, _code);
      }
    } finally {
      _verifying = false;
    }
    // Await gap re-checks: the element may have been disposed while the
    // remote call was in flight, or a concurrent completion may have won.
    if (_completed) return;
    if (!mounted) return;

    if (!ok) {
      // Start the next attempt from empty boxes (see [_clearCode]): also the
      // reason a stale full code can never auto-submit itself again.
      _clearCode();
      _showError(tr(context,
          fr: 'Code incorrect ou expiré. Demandez un nouveau code si besoin.',
          ar: 'الرمز غير صحيح أو منتهي. اطلب رمزاً جديداً عند الحاجة.'));
      return;
    }
    // The token is now VALIDATED and CONSUMED: only at this point may the
    // local session be bound (releasing the isVerified lock).
    //
    // Mark the flow COMPLETE before any unlock attempt: from here on no
    // further issuance/verification may run (the lock also survives the
    // credential-unlock failure branch below, where navigation is blocked).
    _completed = true;
    if (SupabaseAuthService.isConfigured) {
      // LIVE CHANNEL: the remote identity is authenticated — bind/refresh the
      // local record (creating it unlocked when this is the first sign-in:
      // the second factor was just completed server-side, demanding the local
      // demo code again would be nonsense). A binding failure (corrupted
      // storage) blocks navigation exactly like the legacy unlock failure.
      final bound = await UserStore.bindRemoteIdentity(email: widget.email);
      if (!mounted) return;
      if (!bound) {
        _credentialUnlockFailed = true;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr(context,
                fr: "Erreur de session. Recommencez l'inscription.",
                ar: 'حدث خطأ في الجلسة. الرجاء إعادة التسجيل من فضلك.')),
          ),
        );
        return;
      }
    } else {
      // LOCAL CHANNEL: legacy unlock semantics preserved verbatim.
      // If the unlock FAILS while the record EXISTS (corrupted storage,
      // session wiped mid-flow): STOP. No navigation - show the secure
      // error state and block the user from advancing.
      // A MISSING record is not an unlock failure: the security gate (the
      // OTP token) already succeeded, and fresh registration flows create
      // the account after this handshake - navigation may proceed.
      final unlocked = UserStore.markEmailVerified(email: widget.email);
      final recordExists = UserStore.hasCredentialRecord(email: widget.email);
      if (!unlocked && recordExists) {
        _credentialUnlockFailed = true;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr(context,
                fr: "Erreur de session. Recommencez l'inscription.",
                ar: 'حدث خطأ في الجلسة. الرجاء إعادة التسجيل من فضلك.')),
          ),
        );
        return;
      }
    }
    // ── "OTP COMPLETED" MARKER (Phase 3U) ──
    // The code was just validated AND consumed: this identity has now
    // completed the handshake on this device, so the next sign-in must enter
    // directly (LoginScreen reads this marker on top of the persisted
    // Supabase session). Written on BOTH channels — remote and local/demo —
    // and idempotent, so a resumed flow can never duplicate it. Best-effort:
    // a storage failure must never block the navigation below.
    await EmailOtpService.markVerifiedForNextLogin(widget.email);
    if (!mounted) return;
    // FACEBOOK-STYLE PASSWORD: the OTP handshake just created/authenticated
    // the remote identity, so the session is valid RIGHT NOW — persist the
    // password chosen at registration onto it. Best-effort: a failure must
    // never block the navigation below (the user still proceeds; a later
    // login simply falls back to OTP).
    if (widget.pendingPassword != null && widget.pendingPassword!.isNotEmpty) {
      final saved =
          await SupabaseAuthService.setPassword(widget.pendingPassword!);
      if (!mounted) return;
      if (!saved && SupabaseAuthService.isConfigured) {
        _showError(tr(context,
            fr: "Vous êtes connecté, mais le mot de passe n'a pas pu être enregistré. Utilisez « Mot de passe oublié » pour le redéfinir.",
            ar: 'تم تسجيل دخولك، لكن تعذّر حفظ كلمة المرور. استعمل «نسيت كلمة المرور» لإعادة تعيينها.'));
      }
    }
    // PHASE 3T (parity with LoginScreen): mirror the persisted registry
    // (subscription · tokens · approval) into the live session stores BEFORE
    // routing, so a returning pro lands with the right state and a client
    // never inherits another identity's stores.
    await AdminStore.syncSessionStoresForCurrentUser();
    if (!mounted) return;
    // Phase 7-5: trigger a verification sync in the background so the
    // fresh session's status is confirmed non-blockingly.
    unawaited(VerificationSyncService.syncNow(force: true));
    // Phase B: re-hydrate orders now that the session is authenticated.
    // Startup hydration (main.dart) ran BEFORE login → RLS returned 0 rows.
    unawaited(RequestStore.hydrateFromSupabase());
    // Phase 4C: hydrate approved pros (client feed).
    unawaited(AdminStore.hydrateApprovedProsFromSupabase());
    FocusScope.of(context).unfocus();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => _postVerificationDestination()),
    );
  }

  /// Post-verification destination (Phase 3T): a RETURNING identity (role
  /// already stored) goes straight to its shell — [ProShell] renders the
  /// pending-approval / suspended / dashboard gates internally and
  /// [ClientShell] skips onboarding; only a brand-new identity (no role yet)
  /// replays onboarding through [LanguageScreen].
  Widget _postVerificationDestination() {
    final u = UserStore.user.value;
    if (u != null && u.isProfessional) return const ProShell();
    if (u?.role != null) return const ClientShell();
    return const LanguageScreen();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              // Secure error state: the OTP was valid but the credential
              // record could not be unlocked. The user is blocked here —
              // no navigation past this point is possible.
              if (_credentialUnlockFailed)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.error),
                  ),
                  child: Text(
                    tr(context,
                        fr: "Erreur de session. Recommencez l'inscription.",
                        ar: 'حدث خطأ في الجلسة. الرجاء إعادة التسجيل من فضلك.'),
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              Text(
                tr(context,
                    fr: 'Vérifiez votre e-mail',
                    ar: 'تحقق من بريدك الإلكتروني'),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(context,
                    fr: 'Entrez le code à 6 chiffres envoyé à\n${widget.email}',
                    ar: 'أدخل الرمز المكوّن من 6 أرقام المرسل إلى\n${widget.email}'),
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              // Delivery unavailable (release builds only): the demo channel is
              // compiled out and no SMTP provider is wired, so no code can be
              // issued. Disclosed explicitly rather than leaving the user
              // waiting for an e-mail that will never arrive.
              if (_deliveryUnavailable)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.error, width: 1),
                  ),
                  child: Text(
                    _deliveryNetworkError
                        ? tr(context,
                            fr:
                                "Échec d'envoi — vérifiez votre connexion Internet puis réessayez.",
                            ar:
                                'فشل الإرسال — تحقّق من اتصالك بالإنترنت ثم أعد المحاولة.')
                        : _deliveryRateLimited
                            ? tr(context,
                                fr:
                                    'Trop de demandes de code. Réessayez dans quelques minutes.',
                                ar:
                                    'طلبات كثيرة للرمز. أعد المحاولة بعد بضع دقائق.')
                            : tr(context,
                                fr: "Aucun service d'envoi d'e-mail n'est configuré : la vérification est indisponible pour le moment.",
                                ar: 'لا توجد خدمة إرسال بريد إلكتروني مُهيّأة: التحقق غير متاح حالياً.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              // Demo delivery banner: the app is fully local (no SMTP), so
              // the issued code is shown here instead of landing in an
              // inbox. Hidden automatically when a real provider is wired.
              if (EmailOtpService.demoMode && _demoCode != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary, width: 1),
                  ),
                  child: Text(
                    tr(context,
                        fr: 'Mode démo — votre code : $_demoCode',
                        ar: 'الوضع التجريبي — رمزك: $_demoCode'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                    _codeLength,
                    (i) => _OtpBox(
                          controller: _controllers[i],
                          focusNode: _focusNodes[i],
                          onChanged: (v) => _onDigitChanged(i, v),
                          onBackspace: () {
                            if (_controllers[i].text.isEmpty && i > 0) {
                              _focusNodes[i - 1].requestFocus();
                            }
                          },
                        )),
              ),
              const SizedBox(height: 28),
              Center(
                child: _resendBlocked
                    // Cooldown active: the action is DISABLED and the live
                    // countdown doubles as the indicator (no hidden tap target,
                    // no double-send within the window).
                    ? Text(
                        tr(context,
                            fr: 'Renvoyer le code dans ${_cooldownLeft}s',
                            ar: 'إعادة إرسال الرمز بعد $_cooldownLeft ث'),
                        style: const TextStyle(color: AppColors.textSecondary),
                      )
                    : TextButton(
                        onPressed: _resend,
                        child: Text(tr(context,
                            fr: 'Renvoyer le code', ar: 'إعادة إرسال الرمز')),
                      ),
              ),
              const SizedBox(height: 48),
              PrimaryActionButton(
                label: tr(context, fr: 'Vérifier', ar: 'تحقق'),
                onPressed: _verify,
                height: 56,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onBackspace,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 56,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: AppColors.background,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
        onChanged: onChanged,
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        onSubmitted: (_) {},
      ),
    );
  }
}
