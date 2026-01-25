import 'package:flutter/material.dart';
import 'image_enhancement_screen.dart';
import '../models/template_model.dart';
import 'store/template_selection_screen.dart';

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 15, 20, 10),
                child: Text(
                  'Famoria Store',
                  style: TextStyle(
                    color: Color(0xFF2891BF),
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),

              // AI Magic Enhance Card (FREE)
              _buildStoreCard(
                context,
                title: 'AI Magic Enhance',
                description: 'Upscale and restore your old photos to 4K quality using local AI.',
                icon: Icons.auto_fix_high,
                tag: 'FREE',
                tagColor: const Color(0xFF10B981), // Green
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ImageEnhancementScreen()),
                  );
                },
              ),

              const SizedBox(height: 20),

              // Calendar
              _buildStoreCard(
                context,
                title: 'Custom Calendars',
                description: 'Design beautiful monthly calendars with your photos.',
                icon: Icons.calendar_month_outlined,
                tag: 'NEW',
                tagColor: const Color(0xFF3B82F6), // Blue
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TemplateSelectionScreen(
                        templateType: TemplateType.calendar,
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 20),

              // Collage
              _buildStoreCard(
                context,
                title: 'Photo Collages',
                description: 'Create stunning photo grids and stories.',
                icon: Icons.grid_view_rounded,
                tag: 'NEW',
                tagColor: const Color(0xFF8B5CF6), // Purple
                onTap: () {
                   Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TemplateSelectionScreen(
                        templateType: TemplateType.collage,
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 20),

              // Physical Albums (Coming Soon)
              _buildStoreCard(
                context,
                title: 'Premium Photo Albums',
                description: 'High-quality hardcover books showcasing your family memories.',
                icon: Icons.menu_book_outlined,
                tag: 'SOON',
                tagColor: const Color(0xFF6B7280), // Grey
                onTap: null,
              ),

              const SizedBox(height: 20),

              // Prints (Coming Soon)
              _buildStoreCard(
                context,
                title: 'Professional Prints',
                description: 'Glossy or matte prints in various sizes delivered to your door.',
                icon: Icons.photo_outlined,
                tag: 'SOON',
                tagColor: const Color(0xFF6B7280), // Grey
                onTap: null,
              ),

              const SizedBox(height: 40),
              
              // Coming Soon Footer
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    'More physical products and services are being added to preserve your legacy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStoreCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required String tag,
    required Color tagColor,
    VoidCallback? onTap,
  }) {
    final bool isAvailable = onTap != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant, 
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isAvailable 
                    ? Theme.of(context).primaryColor.withValues(alpha: 0.05) 
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isAvailable 
                    ? Theme.of(context).primaryColor 
                    : Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isAvailable 
                              ? Theme.of(context).colorScheme.onSurface 
                              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: tagColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: tagColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 14,
                        color: isAvailable 
                          ? Theme.of(context).colorScheme.onSurfaceVariant 
                          : Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
