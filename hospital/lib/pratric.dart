import 'package:flutter/material.dart';
import 'package:hospital/widgets/common.dart';

class BannerSection extends StatefulWidget {
  const BannerSection({super.key});

  @override
  State<BannerSection> createState() => _BannerSectionState();
}

class _BannerSectionState extends State<BannerSection> {
  final PageController _controller = PageController();
  int _currentIndex = 0;

  final List<Map<String, dynamic>> _banners = [
    {
      'title': 'Book a specialist',
      'description':
          'Browse HealthNova doctors by name or speciality and request an appointment in a few taps.',
      'image':
          'https://randomuser.me/api/portraits/men/32.jpg', // replace with your doctor image
      'color': AppColors.surface,
    },
    {
      'title': 'Know your risk',
      'description':
          'Check your risk of diabetes, heart disease and four other conditions.',
      'image': 'https://randomuser.me/api/portraits/women/44.jpg',
      'color': AppColors.surface,
    },
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _controller,
            itemCount: _banners.length,
            onPageChanged: (index) {
              setState(() => _currentIndex = index);
            },
            itemBuilder: (context, index) {
              final banner = _banners[index];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: banner['color'],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            banner['title'],
                            style: AppText.section,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            banner['description'],
                            style: AppText.secondary,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          banner['image'],
                          fit: BoxFit.cover,
                          height: double.infinity,
                          // Offline or blocked: show an icon instead
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(
                                Icons.medical_services_outlined,
                                color: AppColors.inkMuted,
                                size: 32,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_banners.length, (index) {
            final isActive = index == _currentIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isActive ? AppColors.accent : AppColors.border,
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      ],
    );
  }
}
