import 'package:flutter/material.dart';
import 'package:unisphere/app/theme/app_colors.dart';

/// Chooses one of the background inks used by stories, bites and spaces.
class InkPicker extends StatelessWidget {
  const InkPicker({required this.value, required this.onChanged, super.key});

  static const List<String> _names = <String>[
    'Blue',
    'Green',
    'Red',
    'Violet',
    'Slate',
    'Amber',
  ];

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      children: <Widget>[
        for (int i = 0; i < AppColors.storyInks.length; i++)
          Semantics(
            button: true,
            selected: i == value,
            label: '${_names[i]} background',
            child: InkResponse(
              onTap: () => onChanged(i),
              radius: 24,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: AppColors.storyGradient(i),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == value ? scheme.onSurface : scheme.surface,
                      width: 2.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
