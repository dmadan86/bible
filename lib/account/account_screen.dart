import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart'
    show SignInWithAppleButton, SignInWithAppleButtonStyle;

import '../bible/book.dart';
import '../progress/progress.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/verse_marks.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/round_button.dart';
import '../widgets/sheet_parts.dart';
import '../widgets/stroke_icon.dart';
import 'account.dart';

/// The profile of whoever is signed in, or the way to sign in.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: EdgeInsets.only(
              bottom: 30 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundButton(
                    label: 'Back',
                    shapes: StrokeIcon.back,
                    onTap: () => context.go(Destination.mine.path),
                  ),
                ),
              ),
              if (!account.isLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: switch (account.value) {
                    null => const _SignIn(),
                    final account => _Profile(account),
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle _small(AppColors colors) =>
    AppType.sans(size: 14, height: 1.5, color: colors.textDim);

class _SignIn extends ConsumerStatefulWidget {
  const _SignIn();

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _email = TextEditingController();
  final _code = TextEditingController();

  /// Where the code went. Null until one was sent.
  String? _sentTo;
  AccountProblem? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _try(Future<void> Function(AccountGateway) work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    AccountProblem? problem;
    try {
      await work(ref.read(accountGatewayProvider)!);
    } on AccountProblem catch (found) {
      problem = found;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  Future<void> _send() => _try((accounts) async {
    final email = _email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      throw AccountProblem.badEmail;
    }
    await accounts.sendCode(email);
    if (!mounted) return;
    _code.clear();
    setState(() => _sentTo = email);
  });

  Future<void> _confirm() => _try((accounts) async {
    if (_code.text.length != 6) throw AccountProblem.wrongCode;
    await accounts.confirmCode(_sentTo!, _code.text);
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final ways = ref.watch(accountGatewayProvider)?.ways ?? const {};
    final sentTo = _sentTo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        SheetTitle(sentTo == null ? 'Sign in' : 'Enter the code'),
        Text(
          sentTo == null
              ? 'One account for all Waves apps. Everything in this app also '
                    'works without one.'
              : 'Waves sent six digits to $sentTo.',
          style: _small(colors),
        ),
        if (sentTo == null)
          _Field(
            // Each step has a field of its own, so the first is not reused.
            key: const ValueKey('email'),
            controller: _email,
            label: 'Email',
            keyboard: TextInputType.emailAddress,
            hints: const [AutofillHints.email],
            onDone: _send,
          )
        else
          _Field(
            key: const ValueKey('code'),
            controller: _code,
            label: 'Code',
            keyboard: TextInputType.number,
            hints: const [AutofillHints.oneTimeCode],
            formatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onDone: _confirm,
          ),
        if (_problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              problem.words,
              style: AppType.sans(size: 14, height: 1.5, color: colors.text),
            ),
          ),
        SheetButton(
          label: _busy
              ? 'One moment…'
              : sentTo == null
              ? 'Send me a code'
              : 'Sign in',
          primary: true,
          onTap: sentTo == null ? _send : _confirm,
        ),
        if (sentTo == null) ...[
          if (ways.contains(SignInWay.google))
            _GoogleButton(
              onTap: () => _try((a) => a.signInWith(SignInWay.google)),
            ),
          if (ways.contains(SignInWay.apple))
            SignInWithAppleButton(
              text: 'Continue with Apple',
              height: 48,
              style: SignInWithAppleButtonStyle.white,
              borderRadius: const BorderRadius.all(Radius.circular(24)),
              onPressed: () => _try((a) => a.signInWith(SignInWay.apple)),
            ),
          Text(
            'Your highlights, bookmarks and notes stay on this device. '
            'Mine has a backup for them.',
            style: _small(colors),
          ),
        ] else ...[
          SheetButton(label: 'Send a new code', onTap: _send),
          SheetButton(
            label: 'Use another email',
            onTap: () => setState(() {
              _sentTo = null;
              _problem = null;
            }),
          ),
        ],
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.keyboard,
    required this.hints,
    required this.onDone,
    this.formatters,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType keyboard;
  final List<String> hints;
  final VoidCallback onDone;
  final List<TextInputFormatter>? formatters;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      autofillHints: hints,
      inputFormatters: formatters,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => onDone(),
      style: AppType.sans(size: 16, color: colors.text),
      cursorColor: colors.accent,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppType.sans(size: 15, color: colors.textMuted),
        filled: true,
        fillColor: colors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// As Google asks for it: its own sign in its own colours on white.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onTap});

  static const _sign =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
      '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 '
      '2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 '
      '17.74 9.5 24 9.5z"/>'
      '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h'
      '12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 '
      '7.09-17.65z"/>'
      '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14'
      '.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 '
      '10.78l7.97-6.19z"/>'
      '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 '
      '1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 '
      '14.62 48 24 48z"/></svg>';

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              ExcludeSemantics(
                child: SvgPicture.string(_sign, width: 18, height: 18),
              ),
              Flexible(
                child: Text(
                  'Continue with Google',
                  style: AppType.sans(
                    size: 16,
                    weight: FontWeight.w500,
                    color: const Color(0xFF1F1F1F),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Profile extends ConsumerWidget {
  const _Profile(this.account);

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final marks = ref.watch(marksProvider).values;
    final read = Progress.of(Book.values, ref.watch(chaptersReadProvider));
    final title = account.name ?? account.email;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          spacing: 16,
          children: [
            if (title.isNotEmpty)
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: colors.accent,
                  child: FittedBox(
                    child: Text(
                      title.characters.first.toUpperCase(),
                      style: AppType.serif(size: 28, color: colors.onAccent),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SheetTitle(title.isEmpty ? 'Signed in' : title),
                  if (account.name != null && account.email.isNotEmpty)
                    Text(account.email, style: _small(colors)),
                ],
              ),
            ),
          ],
        ),
        Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _Fact('Chapters read', read.inChapters),
                _Fact(
                  'Highlights',
                  '${marks.where((m) => m.highlighted).length}',
                ),
                _Fact(
                  'Bookmarks',
                  '${marks.where((m) => m.bookmark != null).length}',
                ),
                _Fact(
                  'Notes',
                  '${marks.where((m) => m.note.isNotEmpty).length}',
                ),
              ],
            ),
          ),
        ),
        Text(
          'These stay on this device, also after you sign out. Mine has a '
          'backup for them.',
          style: _small(colors),
        ),
        SheetButton(
          label: 'Sign out',
          onTap: () => ref.read(accountGatewayProvider)?.signOut(),
        ),
        SheetButton(
          label: 'Delete account',
          onTap: () => showAppSheet(context, builder: (_) => const _Delete()),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.name, this.value);

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          spacing: 12,
          children: [
            Expanded(child: Text(name, style: _small(colors))),
            Text(
              value,
              style: AppType.sans(
                size: 15,
                weight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Delete extends ConsumerStatefulWidget {
  const _Delete();

  @override
  ConsumerState<_Delete> createState() => _DeleteState();
}

class _DeleteState extends ConsumerState<_Delete> {
  bool _busy = false;
  AccountProblem? _problem;

  Future<void> _delete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final tell = appMessenger(context);
    try {
      await ref.read(accountGatewayProvider)!.delete();
      if (mounted) Navigator.pop(context);
      tell('Your Waves account is deleted.');
    } on AccountProblem catch (problem) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = problem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          const SheetTitle('Delete your Waves account?'),
          Text(
            'This is the account of all Waves apps. Deleting it also removes '
            'what you have in Waves, Waves Business and Remind. It cannot be '
            'undone.\n\nWhat you marked in this app stays on this device.',
            style: _small(colors),
          ),
          if (_problem case final problem?)
            Semantics(
              liveRegion: true,
              child: Text(
                problem.words,
                style: AppType.sans(size: 14, height: 1.5, color: colors.text),
              ),
            ),
          SheetButton(
            label: 'Keep my account',
            primary: true,
            onTap: () => Navigator.pop(context),
          ),
          SheetButton(
            label: _busy ? 'One moment…' : 'Delete it in all Waves apps',
            onTap: _delete,
          ),
        ],
      ),
    );
  }
}
