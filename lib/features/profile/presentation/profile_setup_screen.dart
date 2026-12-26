import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/sign_out.dart';
import 'profile_providers.dart';
import '../../../l10n/l10n.dart';

/// First-run step: pick a display name and a unique username.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .create(
            uid: ref.read(currentUidProvider),
            displayName: _name.text,
            username: _username.text,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.setUpProfile),
        actions: [
          TextButton(
            onPressed: () => signOut(ref),
            child: Text(context.l10n.signOut),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(context.l10n.setUpProfileBody),
              const SizedBox(height: 24),
              TextFormField(
                key: const Key('displayName'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: context.l10n.displayName,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.l10n.enterYourName
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('username'),
                controller: _username,
                maxLength: 20,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: context.l10n.username,
                  prefixText: '@',
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => context.l10n.usernameProblem(v ?? ''),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('saveProfile'),
                onPressed: _busy ? null : _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(context.l10n.continueAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
