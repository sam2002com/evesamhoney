import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// Drop-down of the branches this user may work with.
class BranchField extends StatelessWidget {
  final int? value;
  final String label;
  final String? errorText;
  final ValueChanged<int?> onChanged;
  const BranchField({Key? key, required this.value, required this.onChanged, this.label = 'Managing branch', this.errorText}) : super(key: key);

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
        value: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, errorText: errorText),
        items: [
          for (final b in ApiClient.instance.session?.branches ?? const <Map>[])
            DropdownMenuItem<int>(value: b['id'] as int, child: Text("${b['company']} - ${b['branch']}", overflow: TextOverflow.ellipsis))
        ],
        onChanged: onChanged,
      );
}
