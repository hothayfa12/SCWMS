import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';

/// S25-Dialog — Change Password Dialog.
/// Used both as a modal on `/account` and as the mandatory view when
/// `user.mustChangePassword == true` (`403 PASSWORD_CHANGE_REQUIRED`).
class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({super.key, this.forced = false});

  final bool forced;

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const ChangePasswordDialog(),
    );
  }

  @override
  ConsumerState<ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .changePassword(
            currentPassword: _currentCtrl.text,
            newPassword: _newCtrl.text,
          );
      if (!widget.forced && mounted) {
        Navigator.of(context).pop();
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _submitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to update password. Please try again.';
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: ScwmsColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ScwmsColors.borderOf(context)),
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Change Password',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: ScwmsColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  if (!widget.forced)
                    IconButton(
                      onPressed:
                          _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'Close',
                    ),
                ],
              ),
              if (widget.forced) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ScwmsColors.warningBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Your administrator requires you to change your password before accessing SCWMS. You will be asked to sign in again after updating.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ScwmsColors.warningFg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ScwmsColors.errorBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: ScwmsColors.errorFg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              _FieldLabel('Current Password', required: true),
              const SizedBox(height: 6),
              TextFormField(
                controller: _currentCtrl,
                obscureText: _obscureCurrent,
                decoration: InputDecoration(
                  hintText: '••••••••••••',
                  suffixIcon: IconButton(
                    onPressed:
                        () =>
                            setState(() => _obscureCurrent = !_obscureCurrent),
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
                validator:
                    (v) =>
                        (v == null || v.isEmpty)
                            ? 'Current password is required'
                            : null,
              ),
              const SizedBox(height: 16),
              _FieldLabel('New Password', required: true),
              const SizedBox(height: 6),
              TextFormField(
                controller: _newCtrl,
                obscureText: _obscureNew,
                decoration: InputDecoration(
                  hintText: '••••••••••••',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
                validator: (v) {
                  final value = v ?? '';
                  if (value.length < 12) {
                    return 'Password must be at least 12 characters';
                  }
                  if (utf8.encode(value).length > 72) {
                    return 'Password must be at most 72 UTF-8 bytes';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _FieldLabel('Confirm New Password', required: true),
              const SizedBox(height: 6),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  hintText: '••••••••••••',
                  suffixIcon: IconButton(
                    onPressed:
                        () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v != _newCtrl.text) return 'Passwords do not match';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Use at least 12 characters (maximum 72 bytes) including uppercase, lowercase, and numbers.',
                style: TextStyle(
                  fontSize: 12,
                  color: ScwmsColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.forced)
                    OutlinedButton(
                      onPressed:
                          _submitting
                              ? null
                              : () =>
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .logout(),
                      child: const Text('Sign Out'),
                    )
                  else
                    OutlinedButton(
                      onPressed:
                          _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    child:
                        _submitting
                            ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                            : const Text('Update Password'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.forced) {
      return Scaffold(
        backgroundColor: ScwmsColors.background,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: content,
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: content,
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: ScwmsColors.textPrimaryOf(context),
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ScwmsColors.error,
            ),
          ),
      ],
    );
  }
}
