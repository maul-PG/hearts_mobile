import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class FeedbackEditDialog extends StatefulWidget {
  final Map<String, dynamic> feedback;
  final Function(Map<String, dynamic>) onSave;

  const FeedbackEditDialog({
    super.key,
    required this.feedback,
    required this.onSave,
  });

  @override
  State<FeedbackEditDialog> createState() => _FeedbackEditDialogState();
}

class _FeedbackEditDialogState extends State<FeedbackEditDialog> {
  late TextEditingController _nameController;
  late TextEditingController _nimController;
  late TextEditingController _impressionController;
  late TextEditingController _suggestionController;
  late int _rating;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.feedback['studentName'] ?? '');
    _nimController = TextEditingController(text: widget.feedback['studentNim'] ?? '');
    _impressionController = TextEditingController(text: widget.feedback['impressionText'] ?? '');
    _suggestionController = TextEditingController(text: widget.feedback['suggestionText'] ?? '');
    _rating = widget.feedback['rating'] ?? 5;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _impressionController.dispose();
    _suggestionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.neutral,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      title: const Text('Edit Evaluasi & Masukan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFamily: 'PlayfairDisplay')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama Lengkap'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nimController,
              decoration: const InputDecoration(labelText: 'NIM'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _impressionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Kesan Penggunaan'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _suggestionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Saran & Masukan'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Rating:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                ...List.generate(5, (index) {
                  final star = index + 1;
                  return GestureDetector(
                    onTap: () => setState(() => _rating = star),
                    child: Icon(
                      star <= _rating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 26,
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(100, 38)),
          onPressed: () {
            final updated = Map<String, dynamic>.from(widget.feedback)
              ..['studentName'] = _nameController.text.trim()
              ..['studentNim'] = _nimController.text.trim()
              ..['impressionText'] = _impressionController.text.trim()
              ..['suggestionText'] = _suggestionController.text.trim()
              ..['rating'] = _rating
              ..['updatedAt'] = DateTime.now().toUtc().toIso8601String();

            widget.onSave(updated);
            Navigator.pop(context);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
