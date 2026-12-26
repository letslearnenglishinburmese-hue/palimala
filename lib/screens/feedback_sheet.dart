import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/feedback_service.dart';
import '../services/media_upload_service.dart';

class UserFeedbackSheet extends StatefulWidget {
  final bool isMyanmar;
  final String initialCategory;
  final String? contextLabel;

  const UserFeedbackSheet({
    super.key,
    required this.isMyanmar,
    this.initialCategory = 'bug',
    this.contextLabel,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    String initialCategory = 'bug',
    String? contextLabel,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => UserFeedbackSheet(
        isMyanmar: isMyanmar,
        initialCategory: initialCategory,
        contextLabel: contextLabel,
      ),
    );
  }

  @override
  State<UserFeedbackSheet> createState() => _UserFeedbackSheetState();
}

class _UserFeedbackSheetState extends State<UserFeedbackSheet> {
  late String _category;
  final _messageCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  Uint8List? _previewBytes;
  dynamic _pickedFile;
  bool _submitting = false;
  String? _error;

  bool get _hasSignedInEmail {
    if (Firebase.apps.isEmpty) return false;
    final u = FirebaseAuth.instance.currentUser;
    return u != null && !u.isAnonymous && (u.email ?? '').isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _category = FeedbackService.categories.contains(widget.initialCategory)
        ? widget.initialCategory
        : 'bug';
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  IconData _categoryIcon(String cat) => switch (cat) {
    'bug' => Icons.bug_report_rounded,
    'pali_correction' => Icons.edit_note_rounded,
    'feature' => Icons.lightbulb_outline_rounded,
    _ => Icons.help_outline_rounded,
  };

  Future<void> _pickScreenshot() async {
    try {
      final picked = await MediaUploadService.pickImage();
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedFile = picked;
        _previewBytes = bytes;
      });
    } catch (_) {}
  }

  Future<void> _submit() async {
    final isMm = widget.isMyanmar;
    final msg = _messageCtrl.text.trim();
    if (msg.length < 3) {
      setState(() {
        _error = isMm
            ? 'ကျေးဇူးပြု၍ အနည်းဆုံး စာလုံး ၃ လုံး ရေးပေးပါ။'
            : 'Please write at least 3 characters.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      String? screenshotUrl;
      if (_pickedFile != null && MediaUploadService.isImageUploadEnabled) {
        screenshotUrl = await MediaUploadService.uploadImage(
          _pickedFile,
          folder: 'user_feedback',
        );
      }
      await FeedbackService.submitFeedback(
        category: _category,
        message: msg,
        isMyanmar: isMm,
        screenshotUrl: screenshotUrl,
        contactEmail: _emailCtrl.text.trim(),
        contextLabel: widget.contextLabel,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMm
                ? 'ကျေးဇူးတင်ပါသည် — Super Admin ထံ ပေးပို့ပြီးပါပြီ။'
                : 'Thank you — your feedback was sent to Super Admin.',
          ),
        ),
      );
    } on FeedbackRateLimitException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = isMm
            ? 'ခဏစောင့်ပြီး ${e.remainingSeconds} စက္ကန့်အကြာမှ ထပ်ပို့ပေးပါ။'
            : 'Please wait ${e.remainingSeconds}s before sending again.';
      });
    } on MediaUploadException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = isMm ? e.messageMm : e.messageEn;
      });
    } on Object catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = isMm
            ? 'ပေးပို့၍ မရသေးပါ။ အင်တာနက်လိုင်း စစ်ဆေးပြီး ပြန်ကြိုးစားပါ။'
            : 'Could not send feedback. Check your connection and retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isMm
                    ? 'အကြံပြုရန် / အမှားသတင်းပို့ရန်'
                    : 'Send Feedback / Report Issue',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isMm
                    ? 'အဆင်မပြေသည့်အရာ၊ ပါဠိအမှား သို့မဟုတ် အကြံပြုချက်များကို မြန်မာ/အင်္ဂလိပ်/ပါဠိ မည်သည့်ဘာသာဖြင့်မဆို Super Admin ထံ တိုက်ရိုက်ပို့နိုင်ပါသည်။'
                    : 'Send bugs, Pāḷi corrections, or suggestions directly to the Super Admin in any language.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              if (widget.contextLabel != null &&
                  widget.contextLabel!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        size: 16,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.contextLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in FeedbackService.categories)
                    ChoiceChip(
                      avatar: Icon(_categoryIcon(cat), size: 16),
                      label: Text(FeedbackService.categoryLabel(cat, isMm)),
                      selected: _category == cat,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _messageCtrl,
                enabled: !_submitting,
                maxLines: 4,
                maxLength: 1000,
                decoration: InputDecoration(
                  hintText: isMm
                      ? 'ဖြစ်ပျက်နေသည့်အကြောင်း သို့မဟုတ် အကြံပြုချက်ကို ရေးပေးပါ...'
                      : 'Describe the issue, correction, or suggestion...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              if (!_hasSignedInEmail) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _emailCtrl,
                  enabled: !_submitting,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontFamilyFallback: ['Pyidaungsu'],
                  ),
                  decoration: InputDecoration(
                    labelText: isMm
                        ? 'ပြန်လည်ဆက်သွယ်ရန် အီးမေးလ် (Optional)'
                        : 'Contact email (Optional)',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
              if (MediaUploadService.isImageUploadEnabled) ...[
                const SizedBox(height: 10),
                if (_previewBytes != null)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _previewBytes!,
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                    _pickedFile = null;
                                    _previewBytes = null;
                                  }),
                        ),
                      ),
                    ],
                  )
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : _pickScreenshot,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        isMm
                            ? 'Screenshot ပူးတွဲရန် (Optional)'
                            : 'Attach screenshot (Optional)',
                      ),
                    ),
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: colors.error, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  _submitting
                      ? (isMm ? 'ပေးပို့နေသည်...' : 'Sending...')
                      : (isMm ? 'Super Admin ထံ ပို့မည်' : 'Send to Super Admin'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
