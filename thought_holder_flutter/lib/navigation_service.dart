import 'package:flutter/material.dart';

class NavigationNotifier extends ChangeNotifier {
  /// Bottom tabs, in order. Today is home: it answers "what do I do next?".
  static const int tabToday = 0;
  static const int tabCapture = 1;
  static const int tabLibrary = 2; // board, sort, buckets, trash
  static const int tabGames = 3; // hidden unless Labs is on

  bool _labsEnabled = false;
  bool get labsEnabled => _labsEnabled;
  void setLabsEnabled(bool value) {
    if (_labsEnabled == value) return;
    _labsEnabled = value;
    if (!_labsEnabled && _mainTabIndex == tabGames) {
      _mainTabIndex = tabToday;
    }
    notifyListeners();
  }

  int _mainTabIndex = tabToday; // Open app on Today
  String _streamSubTab = 'sorted'; // When switching to Stream, Sorted is active
  bool _isTrashOpen = false;
  String? _selectedBucket;
  bool _isBoardExpanded = true; // Board tab defaults to full sticky note board

  int get mainTabIndex => _mainTabIndex;
  String get streamSubTab => _streamSubTab;
  bool get isTrashOpen => _isTrashOpen;
  String? get selectedBucket => _selectedBucket;
  bool get isBoardExpanded => _isBoardExpanded;

  void setBoardExpanded(bool expanded) {
    if (_isBoardExpanded != expanded) {
      _isBoardExpanded = expanded;
      notifyListeners();
    }
  }

  void toggleBoardExpanded() {
    _isBoardExpanded = !_isBoardExpanded;
    notifyListeners();
  }

  void setMainTab(int index) {
    if (_mainTabIndex != index) {
      _mainTabIndex = index;
      if (index == tabLibrary) {
        _isBoardExpanded = true;
        _streamSubTab = 'sorted';
        _selectedBucket = null;
        _isTrashOpen = false;
      }
      notifyListeners();
    } else if (index == tabLibrary) {
      if (_isTrashOpen) {
        _isTrashOpen = false;
        _isBoardExpanded = true;
        _streamSubTab = 'sorted';
        _selectedBucket = null;
        notifyListeners();
      } else if (!_isBoardExpanded) {
        // Tapping Board tab while inside Sort returns to the Board
        _isBoardExpanded = true;
        notifyListeners();
      }
    }
  }

  void goToStream({String subTab = 'unsorted'}) {
    _mainTabIndex = tabLibrary;
    _streamSubTab = subTab;
    _isTrashOpen = false;
    _selectedBucket = null;
    _isBoardExpanded = false; // Opens Sort / Stream list
    notifyListeners();
  }

  void goToGames() {
    if (!_labsEnabled) {
      goToToday();
      return;
    }
    _mainTabIndex = tabGames;
    notifyListeners();
  }

  void goToToday() {
    _mainTabIndex = tabToday;
    notifyListeners();
  }

  void goToCapture() {
    _mainTabIndex = tabCapture;
    notifyListeners();
  }

  void setStreamSubTab(String subTab) {
    _streamSubTab = subTab;
    _isTrashOpen = false;
    _selectedBucket = null;
    notifyListeners();
  }

  void toggleTrash() {
    _isTrashOpen = !_isTrashOpen;
    notifyListeners();
  }

  void closeTrash() {
    if (_isTrashOpen) {
      _isTrashOpen = false;
      notifyListeners();
    }
  }

  void selectBucket(String? bucket) {
    _selectedBucket = bucket;
    notifyListeners();
  }
}
