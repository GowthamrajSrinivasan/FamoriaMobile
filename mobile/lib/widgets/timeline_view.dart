import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/memory.dart';
import 'decrypted_image.dart';
import '../screens/photo_viewer_screen.dart';

class TimelinePhoto {
  final String url;
  final String albumId;
  final Memory memory;
  final int photoIndex;
  final DateTime date;

  TimelinePhoto({
    required this.url,
    required this.albumId,
    required this.memory,
    required this.photoIndex,
    required this.date,
  });
}

class TimelineView extends StatefulWidget {
  final List<Memory> memories;

  const TimelineView({super.key, required this.memories});

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> with SingleTickerProviderStateMixin {
  late int _selectedYear;
  late TabController _tabController;
  final int _startYear = 1970;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _tabController = TabController(length: 12, vsync: this, initialIndex: now.month - 1);
    _jumpToLatestIfCurrentEmpty();
  }

  @override
  void didUpdateWidget(TimelineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memories != widget.memories) {
      _jumpToLatestIfCurrentEmpty();
    }
  }

  void _jumpToLatestIfCurrentEmpty() {
    final currentMonth = _tabController.index + 1;
    if (_getPhotosFor(_selectedYear, currentMonth).isNotEmpty) return;

    DateTime? latestDate;
    for (final m in widget.memories) {
      if (m.photoUrls.isEmpty) continue;
      final d = _parseDate(m);
      if (latestDate == null || d.isAfter(latestDate)) {
        latestDate = d;
      }
    }

    if (latestDate != null) {
      _selectedYear = latestDate.year;
      if (_tabController.index != latestDate.month - 1) {
        _tabController.animateTo(latestDate.month - 1);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DateTime _parseDate(Memory memory) {
    // Try parsing the date string
    if (memory.date.isNotEmpty) {
      // Formats to try
      final formats = [
        DateFormat("yyyy-MM-dd"),
        DateFormat("MMMM d, yyyy"), // "October 27, 2023"
        DateFormat("dd/MM/yyyy"),
      ];

      for (var f in formats) {
        try {
          return f.parse(memory.date);
        } catch (_) {}
      }
    }
    // Fallback to createdAt
    return memory.createdAt;
  }

  List<TimelinePhoto> _getPhotosFor(int year, int month) {
    final List<TimelinePhoto> photos = [];
    
    for (var memory in widget.memories) {
      final date = _parseDate(memory);
      if (date.year == year && date.month == month) {
        for (int i = 0; i < memory.photoUrls.length; i++) {
          photos.add(TimelinePhoto(
            url: memory.photoUrls[i],
            albumId: memory.albumId,
            memory: memory,
            photoIndex: i,
            date: date,
          ));
        }
      }
    }
    
    // Sort by date descending (latest first)
    photos.sort((a, b) => b.date.compareTo(a.date));
    return photos;
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final maxYear = _selectedYear > currentYear ? _selectedYear : currentYear;
    final years = List.generate(maxYear - _startYear + 1, (index) => maxYear - index);

    return Column(
      children: [
        // Header with Year Selector and Month Tabs
        Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Year Selector
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedYear,
                    icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColor,
                    ),
                    menuMaxHeight: 300,
                    onChanged: (int? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedYear = newValue;
                        });
                      }
                    },
                    items: years.map<DropdownMenuItem<int>>((int year) {
                      return DropdownMenuItem<int>(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }).toList(),
                  ),
                ),
              ),
              
              // Divider
              Container(
                height: 24,
                width: 1,
                color: Colors.grey.withValues(alpha: 0.2),
              ),

              // Month Tabs
              Expanded(
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  labelColor: Theme.of(context).primaryColor,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: Theme.of(context).primaryColor,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent, // Remove line under tabs
                  tabs: const [
                    Tab(text: 'Jan'),
                    Tab(text: 'Feb'),
                    Tab(text: 'Mar'),
                    Tab(text: 'Apr'),
                    Tab(text: 'May'),
                    Tab(text: 'Jun'),
                    Tab(text: 'Jul'),
                    Tab(text: 'Aug'),
                    Tab(text: 'Sep'),
                    Tab(text: 'Oct'),
                    Tab(text: 'Nov'),
                    Tab(text: 'Dec'),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Expanded Grid Views (One for each month)
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: List.generate(12, (index) {
              final month = index + 1;
              final photos = _getPhotosFor(_selectedYear, month);
              
              if (photos.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.photo_library_outlined, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text(
                        'No memories in ${DateFormat('MMMM').format(DateTime(0, month))}',
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                );
              }

              return GridView.builder(
                padding: const EdgeInsets.all(4),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                  childAspectRatio: 1.0,
                ),
                itemCount: photos.length,
                itemBuilder: (context, i) {
                  final photo = photos[i];
                  return GestureDetector(
                    onTap: () {
                       Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PhotoViewerScreen(
                            memory: photo.memory,
                            initialIndex: photo.photoIndex,
                          ),
                        ),
                      );
                    },
                    child: DecryptedImage(
                      imageUrl: photo.url,
                      albumId: photo.albumId,
                      fit: BoxFit.cover,
                      // Optimize for grid
                      width: 200, 
                      height: 200,
                    ),
                  );
                },
              );
            }),
          ),
        ),
      ],
    );
  }
}
