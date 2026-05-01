import 'package:flutter/material.dart';

class AppLoader1 extends StatelessWidget {
  final bool isLoading;

  const AppLoader1({super.key, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    if (!isLoading) return const SizedBox.shrink();

    return Container(
      color: Colors.black.withOpacity(0.1),
      child: const Center(
        child: SizedBox(
          width: 40,  // ✅ Bada size
          height: 40,
          child: CircularProgressIndicator(
            color: Colors.red,
            strokeWidth: 6, // ✅ Mota
          ),
        ),
      ),
    );
  }

}