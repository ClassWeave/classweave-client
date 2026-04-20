import 'package:flutter/material.dart';

import 'router.dart';
import 'theme.dart';

class ClassWeaveApp extends StatelessWidget {
  const ClassWeaveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ClassWeave',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const AppRouter(),
    );
  }
}
