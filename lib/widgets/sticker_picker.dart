import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'dart:ui';
import '../models/sticker_model.dart';
import '../services/sticker_service.dart';

class StickerPicker extends StatefulWidget {
  final Function(Sticker) onStickerSelected;

  const StickerPicker({
    Key? key,
    required this.onStickerSelected,
  }) : super(key: key);

  @override
  _StickerPickerState createState() => _StickerPickerState();
}

class _StickerPickerState extends State<StickerPicker>
    with SingleTickerProviderStateMixin {
  final StickerService _stickerService = StickerService();
  final TextEditingController _searchController = TextEditingController();
  
  List<StickerPack> _stickerPacks = [];
  List<Sticker> _searchResults = [];
  List<Sticker> _popularStickers = [];
  bool _isLoading = true;
  bool _isSearching = false;
  int _selectedPackIndex = 0;
  
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _loadStickers();
    _loadPopularStickers();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStickers() async {
    try {
      final packs = await _stickerService.getStickerPacks();
      setState(() {
        _stickerPacks = packs;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading stickers: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadPopularStickers() async {
    try {
      final popular = await _stickerService.getPopularStickers();
      setState(() {
        _popularStickers = popular;
      });
    } catch (e) {
      print('Error loading popular stickers: $e');
    }
  }

  Future<void> _searchStickers(String query) async {
    if (query.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    try {
      final results = await _stickerService.searchStickers(query);
      setState(() {
        _searchResults = results;
      });
    } catch (e) {
      print('Error searching stickers: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 400,
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withOpacity(0.9),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withOpacity(0.2),
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    // Drag handle
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Search bar
                    TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search stickers...',
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                        prefixIcon: Icon(Icons.search, color: Colors.white.withOpacity(0.5)),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear, color: Colors.white.withOpacity(0.5)),
                                onPressed: () {
                                  _searchController.clear();
                                  _searchStickers('');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (value) {
                        _searchStickers(value);
                      },
                    ),
                  ],
                ),
              ),

              // Tabs
              if (!_isSearching)
                TabBar(
                  controller: _tabController,
                  indicatorColor: theme.primaryColor,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white.withOpacity(0.5),
                  tabs: const [
                    Tab(text: 'Recent'),
                    Tab(text: 'Popular'),
                    Tab(text: 'Packs'),
                  ],
                ),

              // Content
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : _isSearching
                        ? _buildSearchResults()
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildRecentStickers(),
                              _buildPopularStickers(),
                              _buildStickerPacks(),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Colors.white.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No stickers found',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        return _buildStickerItem(_searchResults[index]);
      },
    );
  }

  Widget _buildRecentStickers() {
    // You can implement recent stickers based on local storage
    return Center(
      child: Text(
        'No recent stickers',
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
        ),
      ),
    );
  }

  Widget _buildPopularStickers() {
    if (_popularStickers.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _popularStickers.length,
      itemBuilder: (context, index) {
        return _buildStickerItem(_popularStickers[index]);
      },
    );
  }

  Widget _buildStickerPacks() {
    if (_stickerPacks.isEmpty) {
      return Center(
        child: Text(
          'No sticker packs available',
          style: TextStyle(
            color: Colors.white.withOpacity(0.5),
          ),
        ),
      );
    }

    return Column(
      children: [
        // Pack selector
        SizedBox(
          height: 60,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: _stickerPacks.length,
            itemBuilder: (context, index) {
              final pack = _stickerPacks[index];
              final isSelected = _selectedPackIndex == index;

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedPackIndex = index;
                  });
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withOpacity(0.2)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? Colors.white.withOpacity(0.5)
                          : Colors.white.withOpacity(0.2),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      pack.name,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white.withOpacity(0.7),
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Stickers grid
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _stickerPacks[_selectedPackIndex].stickers.length,
            itemBuilder: (context, index) {
              return _buildStickerItem(
                _stickerPacks[_selectedPackIndex].stickers[index],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStickerItem(Sticker sticker) {
  print('🎨 Building sticker: ${sticker.name} (${sticker.fileType})');
  
  return GestureDetector(
    onTap: () {
      print('🎨 Tapped sticker: ${sticker.name} (ID: ${sticker.id})');
      widget.onStickerSelected(sticker);
      Navigator.pop(context); // Close picker after selection
    },
    child: Container(
      decoration: BoxDecoration(
        color: Colors.transparent, // TRANSPARENT BACKGROUND
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _buildStickerWidget(sticker),
      ),
    ),
  );
}



Widget _buildStickerWidget(Sticker sticker) {
  // GIF Stickers
  if (sticker.isGif) {
    return Image.network(
      sticker.fileUrl,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white.withOpacity(0.5),
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        print('❌ Error loading GIF sticker: $error');
        return _buildStickerErrorWidget();
      },
    );
  }
  
  // Lottie JSON Stickers (for backward compatibility)
  if (sticker.isLottie && sticker.fileUrl.isNotEmpty) {
    return Lottie.network(
      sticker.fileUrl,
      fit: BoxFit.contain,
      animate: true,
      repeat: true,
      errorBuilder: (context, error, stackTrace) {
        print('❌ Lottie error: $error');
        return _buildStickerThumbnail(sticker);
      },
      frameBuilder: (context, child, composition) {
        if (composition == null) {
          return Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white.withOpacity(0.5),
              ),
            ),
          );
        }
        return child;
      },
    );
  }
  
  // Fallback to thumbnail
  return _buildStickerThumbnail(sticker);
}


Widget _buildStickerErrorWidget() {
  return Center(
    child: Icon(
      Icons.emoji_emotions,
      color: Colors.white.withOpacity(0.3),
      size: 32,
    ),
  );
}

  Widget _buildStickerThumbnail(Sticker sticker) {
    if (sticker.thumbnailUrl != null && sticker.thumbnailUrl!.isNotEmpty) {
      return Image.network(
        sticker.thumbnailUrl!,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.emoji_emotions,
            color: Colors.white.withOpacity(0.3),
          );
        },
      );
    }

    return Icon(
      Icons.emoji_emotions,
      color: Colors.white.withOpacity(0.3),
    );
  }
}