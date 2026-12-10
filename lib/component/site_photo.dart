import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';

/// Opens the camera; null when cancelled or refused.
Future<XFile?> takePhoto(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not open the camera')));
    return null;
  }
}

/// [path] is the record, e.g. /v1/hives/{uuid}. The server keeps one photo per record.
Future<bool> uploadPhoto(ScaffoldMessengerState messenger, String path, XFile photo) async {
  try {
    await ApiClient.instance.request('PUT', '$path/image', body: {'image_base64': base64Encode(await photo.readAsBytes())});
    messenger.showSnackBar(const SnackBar(content: Text('Photo saved')));
    return true;
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Photo not saved: ${e.message}')));
    return false;
  }
}
