// providers/page_provider.dart

import 'package:flutter/foundation.dart';
import 'dart:io';
import '../services/page_service.dart';
import '../models/page_model.dart';
import '../models/post_model.dart';

class PageProvider with ChangeNotifier {
  final PageService _pageService = PageService();
  
  List<PageModel> _pages = [];
  List<PageModel> _myPages = [];
  PageModel? _currentPage;
  List<PostModel> _pagePosts = [];
  List<String> _categories = [];
  
  bool _isLoading = false;
  bool _isPagesLoading = false;
  bool _isPageLoading = false;
  bool _isPostsLoading = false;
  bool _isCreating = false;
  bool _isUpdating = false;
  
  String? _error;
  int _currentPageNumber = 1;
  int _lastPageNumber = 1;
  int _totalPages = 0;
  bool _hasMorePages = true;

  // Getters
  List<PageModel> get pages => _pages;
  List<PageModel> get myPages => _myPages;
  PageModel? get currentPage => _currentPage;
  List<PostModel> get pagePosts => _pagePosts;
  List<String> get categories => _categories;
  
  bool get isLoading => _isLoading;
  bool get isPagesLoading => _isPagesLoading;
  bool get isPageLoading => _isPageLoading;
  bool get isPostsLoading => _isPostsLoading;
  bool get isCreating => _isCreating;
  bool get isUpdating => _isUpdating;
  
  String? get error => _error;
  int get currentPageNumber => _currentPageNumber;
  int get totalPages => _totalPages;
  bool get hasMorePages => _hasMorePages;

  /// Load pages with optional filtering
  Future<void> loadPages({
    int page = 1, 
    String? category, 
    String? search,
    bool refresh = false,
  }) async {
    if (refresh) {
      _pages.clear();
      _currentPageNumber = 1;
    }

    _isPagesLoading = true;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _pageService.getPages(
        page: page,
        category: category,
        search: search,
      );
      
      final List<PageModel> newPages = result['pages'] as List<PageModel>;
      
      if (refresh || page == 1) {
        _pages = newPages;
      } else {
        _pages.addAll(newPages);
      }
      
      _currentPageNumber = result['current_page'] ?? 1;
      _lastPageNumber = result['last_page'] ?? 1;
      _totalPages = result['total'] ?? 0;
      _hasMorePages = _currentPageNumber < _lastPageNumber;
      
      print('Loaded ${newPages.length} pages, total: $_totalPages');
    } catch (e) {
      print('Error loading pages: $e');
      _error = e.toString();
      if (_pages.isEmpty) {
        _pages = [];
      }
    } finally {
      _isPagesLoading = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load more pages (pagination)
  Future<void> loadMorePages({String? category, String? search}) async {
    if (!_hasMorePages || _isPagesLoading) return;
    
    await loadPages(
      page: _currentPageNumber + 1,
      category: category,
      search: search,
      refresh: false,
    );
  }

  /// Load page by ID
  Future<void> loadPageById(String pageId) async {
    _isPageLoading = true;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _currentPage = await _pageService.getPageById(pageId);
      print('Loaded page: ${_currentPage?.name}');
    } catch (e) {
      print('Error loading page: $e');
      _error = e.toString();
      _currentPage = null;
    } finally {
      _isPageLoading = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create new page
  Future<Map<String, dynamic>> createPage({
    required String name,
    required String description,
    required String category,
    String? website,
    String? phone,
    String? email,
    String? address,
    File? profileImage,
    File? coverImage,
  }) async {
    _isCreating = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _pageService.createPage(
        name: name,
        description: description,
        category: category,
        website: website,
        phone: phone,
        email: email,
        address: address,
        profileImage: profileImage,
        coverImage: coverImage,
      );

      if (result['success'] == true) {
        final newPage = result['page'] as PageModel;
        _pages.insert(0, newPage);
        _myPages.insert(0, newPage);
        _currentPage = newPage;
      }

      return result;
    } catch (e) {
      print('Error creating page: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }

  /// Update existing page
  Future<Map<String, dynamic>> updatePage({
    required String pageId,
    required String name,
    required String description,
    required String category,
    String? website,
    String? phone,
    String? email,
    String? address,
    File? profileImage,
    File? coverImage,
  }) async {
    _isUpdating = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _pageService.updatePage(
        pageId: pageId,
        name: name,
        description: description,
        category: category,
        website: website,
        phone: phone,
        email: email,
        address: address,
        profileImage: profileImage,
        coverImage: coverImage,
      );

      if (result['success'] == true) {
        final updatedPage = result['page'] as PageModel;
        
        // Update in pages list
        final pageIndex = _pages.indexWhere((p) => p.id == pageId);
        if (pageIndex >= 0) {
          _pages[pageIndex] = updatedPage;
        }
        
        // Update in my pages list
        final myPageIndex = _myPages.indexWhere((p) => p.id == pageId);
        if (myPageIndex >= 0) {
          _myPages[myPageIndex] = updatedPage;
        }
        
        // Update current page if it matches
        if (_currentPage?.id == pageId) {
          _currentPage = updatedPage;
        }
      }

      return result;
    } catch (e) {
      print('Error updating page: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Delete page
  Future<Map<String, dynamic>> deletePage(String pageId) async {
    try {
      final result = await _pageService.deletePage(pageId);
      
      if (result['success'] == true) {
        _pages.removeWhere((p) => p.id == pageId);
        _myPages.removeWhere((p) => p.id == pageId);
        
        if (_currentPage?.id == pageId) {
          _currentPage = null;
        }
        
        notifyListeners();
      }
      
      return result;
    } catch (e) {
      print('Error deleting page: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Toggle follow/unfollow page
  Future<Map<String, dynamic>> togglePageFollow(String pageId) async {
    try {
      final result = await _pageService.togglePageFollow(pageId);
      
      if (result['success'] == true) {
        final isFollowing = result['is_following'] as bool;
        
        // Update in pages list
        final pageIndex = _pages.indexWhere((p) => p.id == pageId);
        if (pageIndex >= 0) {
          _pages[pageIndex] = _pages[pageIndex].copyWith(
            isFollowing: isFollowing,
            followersCount: isFollowing 
                ? _pages[pageIndex].followersCount + 1
                : _pages[pageIndex].followersCount - 1,
          );
        }
        
        // Update current page if it matches
        if (_currentPage?.id == pageId) {
          _currentPage = _currentPage!.copyWith(
            isFollowing: isFollowing,
            followersCount: isFollowing 
                ? _currentPage!.followersCount + 1
                : _currentPage!.followersCount - 1,
          );
        }
        
        notifyListeners();
      }
      
      return result;
    } catch (e) {
      print('Error toggling page follow: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Load page posts
  Future<void> loadPagePosts(String pageId, {int page = 1, bool refresh = false}) async {
    if (refresh) {
      _pagePosts.clear();
    }

    _isPostsLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _pageService.getPagePosts(pageId, page: page);
      
      final List<PostModel> newPosts = result['posts'] as List<PostModel>;
      
      if (refresh || page == 1) {
        _pagePosts = newPosts;
      } else {
        _pagePosts.addAll(newPosts);
      }
      
      print('Loaded ${newPosts.length} page posts');
    } catch (e) {
      print('Error loading page posts: $e');
      _error = e.toString();
      if (_pagePosts.isEmpty) {
        _pagePosts = [];
      }
    } finally {
      _isPostsLoading = false;
      notifyListeners();
    }
  }

  /// Load my pages
  Future<void> loadMyPages() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _myPages = await _pageService.getMyPages();
      print('Loaded ${_myPages.length} my pages');
    } catch (e) {
      print('Error loading my pages: $e');
      _error = e.toString();
      _myPages = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load categories
  Future<void> loadCategories() async {
    try {
      _categories = await _pageService.getPageCategories();
      notifyListeners();
    } catch (e) {
      print('Error loading categories: $e');
      _categories = [];
    }
  }

  /// Search pages
  Future<void> searchPages(String query) async {
    _isPagesLoading = true;
    _error = null;
    notifyListeners();

    try {
      _pages = await _pageService.searchPages(query);
      print('Found ${_pages.length} pages for query: $query');
    } catch (e) {
      print('Error searching pages: $e');
      _error = e.toString();
      _pages = [];
    } finally {
      _isPagesLoading = false;
      notifyListeners();
    }
  }

  /// Clear current page
  void clearCurrentPage() {
    _currentPage = null;
    _pagePosts.clear();
    notifyListeners();
  }

  /// Clear pages
  void clearPages() {
    _pages.clear();
    _currentPageNumber = 1;
    _hasMorePages = true;
    notifyListeners();
  }

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Refresh pages
  Future<void> refreshPages({String? category, String? search}) async {
    await loadPages(page: 1, category: category, search: search, refresh: true);
  }

  /// Create a post on a page
Future<Map<String, dynamic>> createPagePost({
  required String pageId,
  String? content,
  List<int>? mediaBytes,
  String? mediaFileName,
  String? mediaType,
  String? pollQuestion,
  List<String>? pollOptions,
}) async {
  _isCreating = true;
  _error = null;
  notifyListeners();

  try {
    final result = await _pageService.createPagePost(
      pageId: pageId,
      content: content,
      mediaBytes: mediaBytes,
      mediaFileName: mediaFileName,
      mediaType: mediaType,
      pollQuestion: pollQuestion,
      pollOptions: pollOptions,
    );

    if (result['success'] == true) {
      final newPost = result['post'] as PostModel;
      
      // Add the new post to the beginning of the page posts list
      _pagePosts.insert(0, newPost);
      
      // Update the page's post count
      if (_currentPage != null) {
        _currentPage = _currentPage!.copyWith(
          postsCount: _currentPage!.postsCount + 1,
        );
      }
      
      notifyListeners();
    }

    return result;
  } catch (e) {
    print('Error creating page post: $e');
    return {
      'success': false,
      'message': 'Error: $e',
    };
  } finally {
    _isCreating = false;
    notifyListeners();
  }
}


Future<Map<String, dynamic>> generateSoccerPosts({
  String? pageId,
  String competition = 'PL',
  int days = 3,
}) async {
  return await _pageService.generateSoccerPosts(
    pageId: pageId,
    competition: competition,
    days: days,
  );
}

  Future<Map<String, dynamic>> getSoccerCompetitions() async {
  return await _pageService.getSoccerCompetitions();
}


}