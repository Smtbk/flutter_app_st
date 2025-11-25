import 'package:flutter/material.dart';

extension BuildContextShowMessage on BuildContext {

  void showAppMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(this).clearSnackBars();

    final double screenWidth = MediaQuery.of(this).size.width;
    final bool isWideScreen = screenWidth > 600;

    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
        ),
        duration: const Duration(seconds: 2),
        
        behavior: isWideScreen ? SnackBarBehavior.floating : SnackBarBehavior.fixed,
        width: isWideScreen ? 400 : null,
        
        backgroundColor: isError 
            ? Theme.of(this).colorScheme.error 
            : null,
      ),
    );
  }
}