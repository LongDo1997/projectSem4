import 'package:flutter/material.dart';
import 'shop_api.dart';

class GiftMessageField extends StatefulWidget {
  const GiftMessageField({
    super.key,
    required this.api,
    required this.controller,
    this.enabled = true,
  });
  final ShopApi api;
  final TextEditingController controller;
  final bool enabled;
  @override
  State<GiftMessageField> createState() => _GiftMessageFieldState();
}

class _GiftMessageFieldState extends State<GiftMessageField> {
  List<MessageSuggestion> suggestions = [];
  List<Occasion> occasions = [];
  String selectedOccasion = '';
  String? chosenTemplate;
  List<String> get messages => suggestions
      .where(
        (item) =>
            selectedOccasion.isEmpty || item.occasionId == selectedOccasion,
      )
      .map((item) => item.content)
      .toSet()
      .toList();
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await Future.wait<dynamic>([
        widget.api.messages(),
        widget.api.occasions(),
      ]);
      if (mounted)
        setState(() {
          suggestions = result[0] as List<MessageSuggestion>;
          occasions = result[1] as List<Occasion>;
          if (!occasions.any((item) => item.id == selectedOccasion))
            selectedOccasion = '';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'Message suggestions could not be loaded. You can still write your own.',
        );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Occasion', style: TextStyle(fontSize: 13)),
      const SizedBox(height: 7),
      InputDecorator(
        decoration: const InputDecoration(labelText: 'Choose an occasion'),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const ValueKey('message-occasion'),
            isExpanded: true,
            value: selectedOccasion,
            items: [
              const DropdownMenuItem(value: '', child: Text('All occasions')),
              for (final occasion in occasions)
                DropdownMenuItem(
                  value: occasion.id,
                  child: Text(occasion.name),
                ),
            ],
            onChanged: !widget.enabled || loading
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() {
                      selectedOccasion = value;
                      if (chosenTemplate != null &&
                          widget.controller.text == chosenTemplate &&
                          !messages.contains(chosenTemplate)) {
                        widget.controller.clear();
                      }
                      chosenTemplate = null;
                    });
                  },
          ),
        ),
      ),
      const SizedBox(height: 16),
      const Text('Gift message / Order notes', style: TextStyle(fontSize: 13)),
      const SizedBox(height: 7),
      if (loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Loading message suggestions...',
            style: TextStyle(fontSize: 12),
          ),
        )
      else if (error != null) ...[
        Text(error!, style: const TextStyle(fontSize: 12)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: widget.enabled ? load : null,
            child: const Text('Retry suggestions'),
          ),
        ),
      ] else if (messages.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'No suggestions yet. Write your own message below.',
            style: TextStyle(fontSize: 12),
          ),
        )
      else
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.controller,
          builder: (context, value, _) => InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Choose a message or write your own',
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey('message-suggestions'),
                isExpanded: true,
                value: messages.contains(value.text) ? value.text : '',
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Write my own message'),
                  ),
                  for (final content in messages)
                    DropdownMenuItem(
                      value: content,
                      child: Text(
                        content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: !widget.enabled
                    ? null
                    : (content) {
                        if (content == null) return;
                        chosenTemplate = content.isEmpty ? null : content;
                        widget.controller.value = TextEditingValue(
                          text: content,
                          selection: TextSelection.collapsed(
                            offset: content.length,
                          ),
                        );
                      },
              ),
            ),
          ),
        ),
      const SizedBox(height: 12),
      TextFormField(
        key: const ValueKey('delivery-note'),
        controller: widget.controller,
        enabled: widget.enabled,
        maxLines: 4,
        maxLength: 255,
        decoration: const InputDecoration(
          hintText:
              'Choose a suggestion above or write a little message of love...',
          helperText:
              'Optional. You can edit a suggested message before placing your order.',
          helperMaxLines: 2,
        ),
        validator: (value) => (value?.trim().length ?? 0) > 255
            ? 'Message must not exceed 255 characters'
            : null,
      ),
    ],
  );
}
