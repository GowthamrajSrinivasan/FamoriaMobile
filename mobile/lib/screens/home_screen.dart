import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/album.dart';
import '../models/memory.dart';
import '../models/user_profile.dart';
import '../services/album_service.dart';
import '../services/memory_service.dart';
import '../services/user_service.dart';
import '../widgets/timeline_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MemoryService _memoryService = MemoryService();
  final AlbumService _albumService = AlbumService();
  final UserService _userService = UserService();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String? _selectedAlbumId;
  int? _selectedYear;
  String? _selectedAuthorId;
  List<Memory> _latestMemories = const [];

  bool get _hasActiveFilters =>
      _selectedAlbumId != null ||
      _selectedYear != null ||
      _selectedAuthorId != null;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _extractYear(Memory memory) {
    if (memory.date.isNotEmpty) {
      for (final format in [
        DateFormat('yyyy-MM-dd'),
        DateFormat('MMMM d, yyyy'),
        DateFormat('dd/MM/yyyy'),
      ]) {
        try {
          return format.parse(memory.date).year;
        } catch (_) {}
      }
    }
    return memory.createdAt.year;
  }

  bool _matchesFilters(Memory m) {
    if (_selectedAlbumId != null && m.albumId != _selectedAlbumId) {
      return false;
    }
    if (_selectedAuthorId != null && m.authorId != _selectedAuthorId) {
      return false;
    }
    if (_selectedYear != null && _extractYear(m) != _selectedYear) {
      return false;
    }
    if (_searchQuery.isEmpty) return true;

    return m.title.toLowerCase().contains(_searchQuery) ||
        m.location.toLowerCase().contains(_searchQuery) ||
        m.description.toLowerCase().contains(_searchQuery) ||
        m.date.toLowerCase().contains(_searchQuery) ||
        m.tags.any((t) => t.toLowerCase().contains(_searchQuery));
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedAlbumId = null;
      _selectedYear = null;
      _selectedAuthorId = null;
    });
  }

  Future<void> _showFilterSheet() async {
    final years = _latestMemories.map(_extractYear).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final authorIds = _latestMemories
        .map((m) => m.authorId)
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final authorNames = <String, String>{};
    await Future.wait(authorIds.map((uid) async {
      final profile = await _userService.getUserProfile(uid);
      if (profile != null && profile.name.isNotEmpty) {
        authorNames[uid] = profile.name;
      }
    }));

    if (!mounted) return;

    String? tempAlbumId = _selectedAlbumId;
    int? tempYear = _selectedYear;
    String? tempAuthorId = _selectedAuthorId;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final theme = Theme.of(ctx);
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.72,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Filter Memories',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempAlbumId = null;
                            tempYear = null;
                            tempAuthorId = null;
                          });
                        },
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (years.isNotEmpty) ...[
                            const Text(
                              'Year',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('All Years'),
                                  selected: tempYear == null,
                                  onSelected: (_) => setModalState(() => tempYear = null),
                                ),
                                ...years.map((year) => ChoiceChip(
                                      label: Text('$year'),
                                      selected: tempYear == year,
                                      onSelected: (_) => setModalState(() =>
                                          tempYear = tempYear == year ? null : year),
                                    )),
                              ],
                            ),
                            const SizedBox(height: 18),
                          ],
                          const Text(
                            'Album',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          StreamBuilder<List<Album>>(
                            stream: _albumService.getAlbumsStream(),
                            builder: (context, albumSnap) {
                              final albums = albumSnap.data ?? [];
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    label: const Text('All Albums'),
                                    selected: tempAlbumId == null,
                                    onSelected: (_) =>
                                        setModalState(() => tempAlbumId = null),
                                  ),
                                  ...albums.map((album) => ChoiceChip(
                                        label: Text(
                                          album.name.isNotEmpty ? album.name : 'Untitled',
                                        ),
                                        selected: tempAlbumId == album.id,
                                        onSelected: (_) => setModalState(() =>
                                            tempAlbumId = tempAlbumId == album.id
                                                ? null
                                                : album.id),
                                      )),
                                ],
                              );
                            },
                          ),
                          if (authorIds.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Family Member',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('Everyone'),
                                  selected: tempAuthorId == null,
                                  onSelected: (_) =>
                                      setModalState(() => tempAuthorId = null),
                                ),
                                ...authorIds.map((uid) {
                                  final label = authorNames[uid] ?? 'Member';
                                  return ChoiceChip(
                                    label: Text(label),
                                    selected: tempAuthorId == uid,
                                    onSelected: (_) => setModalState(() =>
                                        tempAuthorId =
                                            tempAuthorId == uid ? null : uid),
                                  );
                                }),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _selectedAlbumId = tempAlbumId;
                          _selectedYear = tempYear;
                          _selectedAuthorId = tempAuthorId;
                        });
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2891BF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Apply Filters',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 5),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.trim().toLowerCase();
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Search title, place, tags...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      IconButton(
                        icon: Icon(Icons.close, color: Colors.grey.shade600, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _showFilterSheet,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.tune,
                            color: _hasActiveFilters
                                ? const Color(0xFF2891BF)
                                : Colors.grey.shade600,
                            size: 22,
                          ),
                          if (_hasActiveFilters)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF2891BF),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Timeline View
            Expanded(
              child: StreamBuilder<DocumentSnapshot>(
                stream: FirebaseAuth.instance.currentUser != null
                    ? FirebaseFirestore.instance
                        .collection('users')
                        .doc(FirebaseAuth.instance.currentUser!.uid)
                        .snapshots()
                    : const Stream.empty(),
                builder: (context, userSnapshot) {
                  String? activeFamilyId;
                  if (userSnapshot.hasData &&
                      userSnapshot.data!.exists &&
                      userSnapshot.data!.data() != null) {
                    activeFamilyId = UserProfile.fromMap(
                      userSnapshot.data!.data() as Map<String, dynamic>,
                    ).activeFamilyId;
                  }

                  return StreamBuilder<List<Memory>>(
                    stream: _memoryService.getMemoriesStream(familyId: activeFamilyId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: CircularProgressIndicator(
                            color: Theme.of(context).primaryColor,
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }

                      final allMemories = snapshot.data ?? [];
                      _latestMemories = allMemories;
                      final memories = allMemories.where(_matchesFilters).toList();

                      if (memories.isEmpty) {
                        final isFiltered =
                            allMemories.isNotEmpty && (_searchQuery.isNotEmpty || _hasActiveFilters);
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isFiltered
                                    ? Icons.filter_alt_off_outlined
                                    : Icons.auto_awesome_outlined,
                                size: 64,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                isFiltered ? 'No matching memories' : 'No memories yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isFiltered
                                    ? 'Try adjusting your search or filters'
                                    : 'Tap the Upload button to add your first memory',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                              if (isFiltered) ...[
                                const SizedBox(height: 16),
                                TextButton.icon(
                                  onPressed: _clearAllFilters,
                                  icon: const Icon(Icons.clear_all),
                                  label: const Text('Clear filters'),
                                ),
                              ],
                            ],
                          ),
                        );
                      }

                      return TimelineView(memories: memories);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
