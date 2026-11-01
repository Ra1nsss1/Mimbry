import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('mimbry')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Привіт, читачу!',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: AppColors.text),
            ),
            const SizedBox(height: 8),
            const Text(
              'Тут у кожної книжки своє місце.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 28),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 52,
                      color: AppColors.primary,
                    ),
                    SizedBox(height: 16),
                    Text('Твоя бібліотека починається тут.'),
                    SizedBox(height: 8),
                    Text(
                      'Додавання книг з’явиться на наступному етапі.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
