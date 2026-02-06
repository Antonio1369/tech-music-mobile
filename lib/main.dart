import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isDarkMode = true; // Changed to true for dark mode by default

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Antonio Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: AppBarTheme(
          elevation: 0,
          centerTitle: true,
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 4,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.black87),
          bodyMedium: TextStyle(color: Colors.black87),
          headlineSmall: TextStyle(color: Colors.black),
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.deepPurple,
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: true,
          backgroundColor: Color(0xFF1E1E1E),
        ),
        cardTheme: CardThemeData(
          elevation: 8,
          color: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
        ),
      ),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: MusicPlayerHome(toggleTheme: _toggleTheme, isDarkMode: _isDarkMode),
    );
  }
}

enum RepeatMode { off, all, one }

class MusicPlayerHome extends StatefulWidget {
  const MusicPlayerHome({super.key, required this.toggleTheme, required this.isDarkMode});

  final VoidCallback toggleTheme;
  final bool isDarkMode;

  @override
  State<MusicPlayerHome> createState() => _MusicPlayerHomeState();
}

class _MusicPlayerHomeState extends State<MusicPlayerHome> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  String? _currentFile;
  List<String> _playlist = [];
  List<String> _libraryFiles = [];
  List<String> _filteredLibraryFiles = [];
  int _currentIndex = -1;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isMultiSelectMode = false;
  Set<String> _selectedFiles = {};
  bool _isShuffle = false;
  RepeatMode _repeatMode = RepeatMode.off;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handlePlaybackCompletion();
      }
      setState(() {
        _isPlaying = state.playing;
      });
    });
    
    _audioPlayer.durationStream.listen((duration) {
      setState(() {
        _duration = duration ?? Duration.zero;
      });
    });
    
    _audioPlayer.positionStream.listen((position) {
      setState(() {
        _position = position;
      });
    });

    // Cargar biblioteca automáticamente al iniciar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadLibrary();
    });
  }

  void _handlePlaybackCompletion() {
    if (_repeatMode == RepeatMode.one) {
      _playFile(_playlist[_currentIndex]);
    } else if (_repeatMode == RepeatMode.all) {
      _playNext();
    } else {
      // No repeat, stop or go to next if available
      if (_currentIndex < _playlist.length - 1) {
        _playNext();
      }
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _pickAndPlayFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
    );

    if (result != null) {
      String? filePath = result.files.single.path;
      if (filePath != null) {
        await _audioPlayer.setFilePath(filePath);
        setState(() {
          _currentFile = result.files.single.name;
          _playlist = [filePath];
          _currentIndex = 0;
        });
      }
    }
  }

  void _playPause() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play();
    }
    setState(() {
      _isPlaying = !_isPlaying;
    });
  }

  void _playNext() {
    if (_currentIndex < _playlist.length - 1) {
      _currentIndex++;
      _playFile(_playlist[_currentIndex]);
    }
  }

  void _playPrevious() {
    if (_currentIndex > 0) {
      _currentIndex--;
      _playFile(_playlist[_currentIndex]);
    }
  }

  Future<void> _playFile(String path) async {
    await _audioPlayer.setFilePath(path);
    setState(() {
      _currentFile = path.split('/').last;
    });
    await _audioPlayer.play();
    setState(() {
      _isPlaying = true;
    });
  }

  void _playNow(String path) {
    setState(() {
      _playlist = [path];
      _currentIndex = 0;
    });
    _playFile(path);
  }

  void _addToQueue(String path) {
    setState(() {
      _playlist.add(path);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Agregado a la cola: ${path.split('/').last}')),
    );
  }

  void _addSelectedToQueue() {
    setState(() {
      _playlist.addAll(_selectedFiles);
      _selectedFiles.clear();
      _isMultiSelectMode = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Selected songs added to queue')),
    );
  }

  Future<void> _loadLibrary() async {
    var status = await Permission.manageExternalStorage.request();
    if (status.isGranted) {
      Directory musicDir = Directory('/storage/emulated/0/Music');
      if (await musicDir.exists()) {
        List<FileSystemEntity> files = musicDir.listSync(recursive: true);
        List<String> musicFiles = files
            .where((file) => file is File && (file.path.endsWith('.mp3') || file.path.endsWith('.wav') || file.path.endsWith('.m4a') || file.path.endsWith('.flac') || file.path.endsWith('.aac') || file.path.endsWith('.ogg') || file.path.endsWith('.wma') || file.path.endsWith('.opus')))
            .map((file) => file.path)
            .toList();
        setState(() {
          _libraryFiles = musicFiles;
          _filteredLibraryFiles = List.from(musicFiles);
        });
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permiso denegado. Ve a Configuración > Apps > [Esta app] > Permisos y habilita "Todos los archivos"')),
      );
    }
  }

  void _renameFile(String filePath) async {
    String fileName = filePath.split('/').last;
    String extension = fileName.split('.').last;
    String baseName = fileName.substring(0, fileName.length - extension.length - 1);

    TextEditingController controller = TextEditingController(text: baseName);

    String? newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Song'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Enter new name'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && newName != baseName) {
      try {
        File file = File(filePath);
        String newPath = filePath.replaceFirst(fileName, '$newName.$extension');
        await file.rename(newPath);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Renamed to $newName.$extension')),
        );
        _loadLibrary(); // Reload library
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error renaming file: $e')),
        );
      }
    }
  }

  void _deleteFile(String filePath) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Song'),
        content: const Text('Are you sure you want to delete this song? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        File file = File(filePath);
        await file.delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Song deleted')),
        );
        _loadLibrary(); // Reload library
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting file: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.music_note, size: 28),
              SizedBox(width: 8),
              Text('Antonio Music', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
              onPressed: widget.toggleTheme,
            ),
          ],
          bottom: TabBar(
            indicatorWeight: 3,
            labelColor: widget.isDarkMode ? Colors.white : Colors.black,
            unselectedLabelColor: widget.isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
            tabs: const [
              Tab(icon: Icon(Icons.play_circle_filled), text: 'Player'),
              Tab(icon: Icon(Icons.library_music), text: 'Library'),
              Tab(icon: Icon(Icons.queue_music), text: 'Queue'),
              Tab(icon: Icon(Icons.download), text: 'Download'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Player Tab
            _buildPlayerTab(),
            // Library Tab
            _buildLibraryTab(),
            // Queue Tab
            _buildQueueTab(),
            // Download Tab
            _buildDownloadTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerTab() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: widget.isDarkMode 
            ? [const Color(0xFF1E1E1E), const Color(0xFF121212)]
            : [Colors.deepPurple.shade50, Colors.white],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Album Art Placeholder
              Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [Colors.deepPurple.shade400, Colors.purple.shade800],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.deepPurple.withOpacity(0.5),
                      blurRadius: 30,
                      offset: const Offset(0, 15),
                    ),
                  ],
                ),
                child: const Icon(Icons.music_note, size: 120, color: Colors.white),
              ),
              const SizedBox(height: 40),
              
              // Song Title
              if (_currentFile != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _currentFile!,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                Text(
                  'No song playing',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Antonio Music Player',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 40),
              
              // Progress Bar
              if (_currentFile != null)
                Column(
                  children: [
                    Slider(
                      value: _position.inSeconds.toDouble(),
                      max: _duration.inSeconds.toDouble().clamp(0.0, double.infinity),
                      onChanged: (value) async {
                        await _audioPlayer.seek(Duration(seconds: value.toInt()));
                      },
                      activeColor: Colors.deepPurple,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_formatDuration(_position)),
                          Text(_formatDuration(_duration)),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 30),
              
              // Playback Controls
              if (_currentFile != null)
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Main controls row
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.skip_previous),
                              onPressed: _currentIndex > 0 ? _playPrevious : null,
                              iconSize: 36,
                              color: Colors.deepPurple,
                            ),
                            const SizedBox(width: 12),
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [Colors.deepPurple.shade400, Colors.purple.shade700],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.deepPurple.withOpacity(0.4),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                                onPressed: _playPause,
                                iconSize: 48,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              icon: const Icon(Icons.skip_next),
                              onPressed: _currentIndex < _playlist.length - 1 ? _playNext : null,
                              iconSize: 36,
                              color: Colors.deepPurple,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Secondary controls row
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.stop),
                              onPressed: () async {
                                await _audioPlayer.stop();
                                setState(() {
                                  _isPlaying = false;
                                });
                              },
                              iconSize: 28,
                              color: Colors.red,
                            ),
                            const SizedBox(width: 16),
                            IconButton(
                              icon: Icon(_isShuffle ? Icons.shuffle : Icons.shuffle_outlined),
                              onPressed: _toggleShuffle,
                              iconSize: 28,
                              color: _isShuffle ? Colors.deepPurple : Colors.grey,
                            ),
                            const SizedBox(width: 16),
                            IconButton(
                              icon: _getRepeatIcon(),
                              onPressed: _cycleRepeatMode,
                              iconSize: 28,
                              color: _repeatMode != RepeatMode.off ? Colors.deepPurple : Colors.grey,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLibraryTab() {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Music Library (${_libraryFiles.length} songs)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          if (_libraryFiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search songs...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
                onChanged: _filterLibrary,
              ),
            ),
          Expanded(
            child: _libraryFiles.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.library_music, size: 80, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'Loading music library...',
                          style: TextStyle(fontSize: 18, color: Colors.black87),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Grant permissions if prompted',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: _filteredLibraryFiles.length,
                    itemBuilder: (context, index) {
                      String fileName = _filteredLibraryFiles[index].split('/').last;
                      bool isSelected = _selectedFiles.contains(_filteredLibraryFiles[index]);
                      
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        child: ListTile(
                          leading: _isMultiSelectMode
                              ? Checkbox(
                                  value: isSelected,
                                  onChanged: (bool? value) {
                                    setState(() {
                                      if (value == true) {
                                        _selectedFiles.add(_filteredLibraryFiles[index]);
                                      } else {
                                        _selectedFiles.remove(_filteredLibraryFiles[index]);
                                      }
                                    });
                                  },
                                )
                              : CircleAvatar(
                                  backgroundColor: Colors.deepPurple.shade100,
                                  child: Icon(Icons.music_note, color: Colors.deepPurple),
                                ),
                          title: Text(
                            fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: _isMultiSelectMode
                              ? null
                              : PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'rename') {
                                      _renameFile(_filteredLibraryFiles[index]);
                                    } else if (value == 'delete') {
                                      _deleteFile(_filteredLibraryFiles[index]);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'rename',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit, color: Colors.blue),
                                          SizedBox(width: 8),
                                          Text('Rename'),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete, color: Colors.red),
                                          SizedBox(width: 8),
                                          Text('Delete'),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                          onTap: _isMultiSelectMode
                              ? () {
                                  setState(() {
                                    if (isSelected) {
                                      _selectedFiles.remove(_filteredLibraryFiles[index]);
                                    } else {
                                      _selectedFiles.add(_filteredLibraryFiles[index]);
                                    }
                                  });
                                }
                              : () => _playNow(_filteredLibraryFiles[index]),
                          onLongPress: () {
                            setState(() {
                              if (!_isMultiSelectMode) {
                                _isMultiSelectMode = true;
                                _selectedFiles.clear();
                              }
                              if (isSelected) {
                                _selectedFiles.remove(_filteredLibraryFiles[index]);
                              } else {
                                _selectedFiles.add(_filteredLibraryFiles[index]);
                              }
                            });
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: _isMultiSelectMode
          ? FloatingActionButton.extended(
              onPressed: _selectedFiles.isNotEmpty ? _addSelectedToQueue : () {
                setState(() {
                  _isMultiSelectMode = false;
                  _selectedFiles.clear();
                });
              },
              icon: Icon(_selectedFiles.isNotEmpty ? Icons.queue_music : Icons.cancel),
              label: Text(_selectedFiles.isNotEmpty ? 'Add ${_selectedFiles.length} to Queue' : 'Cancel'),
              backgroundColor: _selectedFiles.isNotEmpty ? Colors.deepPurple : Colors.grey,
            )
          : null,
    );
  }

  void _toggleShuffle() {
    setState(() {
      _isShuffle = !_isShuffle;
      if (_isShuffle) {
        _playlist.shuffle();
        _currentIndex = 0; // Reset to first after shuffle
      }
    });
  }

  void _cycleRepeatMode() {
    setState(() {
      switch (_repeatMode) {
        case RepeatMode.off:
          _repeatMode = RepeatMode.all;
          break;
        case RepeatMode.all:
          _repeatMode = RepeatMode.one;
          break;
        case RepeatMode.one:
          _repeatMode = RepeatMode.off;
          break;
      }
    });
  }

  void _filterLibrary(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredLibraryFiles = List.from(_libraryFiles);
      } else {
        _filteredLibraryFiles = _libraryFiles
            .where((file) => file.split('/').last.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  Icon _getRepeatIcon() {
    switch (_repeatMode) {
      case RepeatMode.off:
        return const Icon(Icons.repeat);
      case RepeatMode.all:
        return const Icon(Icons.repeat);
      case RepeatMode.one:
        return const Icon(Icons.repeat_one);
    }
  }

  Widget _buildQueueTab() {
    return _playlist.isEmpty
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.queue_music, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'Queue is empty',
                  style: TextStyle(fontSize: 18, color: Colors.black87),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add songs from your library',
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          )
        : ReorderableListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: _playlist.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) {
                  newIndex -= 1;
                }
                final item = _playlist.removeAt(oldIndex);
                _playlist.insert(newIndex, item);
                
                if (_currentIndex == oldIndex) {
                  _currentIndex = newIndex;
                } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
                  _currentIndex--;
                } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
                  _currentIndex++;
                }
              });
            },
            itemBuilder: (context, index) {
              String fileName = _playlist[index].split('/').last;
              bool isPlaying = _currentIndex == index;
              
              return Dismissible(
                key: Key(_playlist[index]),
                onDismissed: (direction) {
                  setState(() {
                    _playlist.removeAt(index);
                    if (_currentIndex >= index && _currentIndex > 0) {
                      _currentIndex--;
                    }
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Removed: $fileName')),
                  );
                },
                background: Container(
                  color: Colors.red,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                child: Card(
                  margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  color: isPlaying ? Colors.deepPurple.shade50 : null,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isPlaying ? Colors.deepPurple : Colors.grey.shade300,
                      child: Icon(
                        isPlaying ? Icons.play_arrow : Icons.music_note,
                        color: isPlaying ? Colors.white : Colors.grey.shade700,
                      ),
                    ),
                    title: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    subtitle: isPlaying ? const Text('Now playing', style: TextStyle(color: Colors.deepPurple)) : null,
                    trailing: Icon(Icons.drag_handle, color: Colors.grey.shade400),
                    onTap: () {
                      _currentIndex = index;
                      _playFile(_playlist[index]);
                    },
                  ),
                ),
              );
            },
          );
  }

  Widget _buildDownloadTab() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: widget.isDarkMode 
            ? [const Color(0xFF1E1E1E), const Color(0xFF121212)]
            : [Colors.deepPurple.shade50, Colors.white],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.download, size: 80, color: Colors.deepPurple),
              const SizedBox(height: 16),
              Text(
                'Download Music',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'For legal music downloads, use these recommended services:',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.music_note, color: Colors.green),
                        title: const Text('Spotify'),
                        subtitle: const Text('Premium subscription for offline downloads'),
                        onTap: () => _launchURL('https://www.spotify.com'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: Icon(Icons.library_music, color: Colors.blue),
                        title: const Text('Apple Music'),
                        subtitle: const Text('High-quality downloads'),
                        onTap: () => _launchURL('https://www.apple.com/apple-music/'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: Icon(Icons.album, color: Colors.purple),
                        title: const Text('Amazon Music'),
                        subtitle: const Text('Purchase and download tracks'),
                        onTap: () => _launchURL('https://www.amazon.com/music'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: Icon(Icons.cloud_download, color: Colors.orange),
                        title: const Text('YouTube Music'),
                        subtitle: const Text('Legal streaming and downloads'),
                        onTap: () => _launchURL('https://music.youtube.com'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Remember: Always download music legally to support artists!',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _launchURL(String url) async {
    // Note: This would require url_launcher package
    // For now, just show a snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Open: $url')),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}
