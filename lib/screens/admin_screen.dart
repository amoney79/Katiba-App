import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/novel.dart';
import '../services/supa_base_service.dart';

class AdminStoryCreatorScreen extends StatefulWidget {
  final Novel? initialNovel;
  final Chapter? initialChapterToEdit;

  const AdminStoryCreatorScreen({
    super.key,
    this.initialNovel,
    this.initialChapterToEdit,
  });

  @override
  State<AdminStoryCreatorScreen> createState() => _AdminStoryCreatorScreenState();
}

class _AdminStoryCreatorScreenState extends State<AdminStoryCreatorScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _genreController = TextEditingController();
  final _synopsisController = TextEditingController();
  final _chapterTitleController = TextEditingController();
  final _contentController = TextEditingController();

  File? _selectedImageFile;
  String? _selectedImageName;
  bool _isUploading = false;

  // Creation Mode: 0 = New Novel, 1 = Add New Chapter, 2 = Edit Existing Chapter
  int _creationMode = 0;
  int _chapterNumber = 1;
  Novel? _selectedExistingNovel;
  Chapter? _selectedExistingChapter;

  static const String _draftTitleKey = 'admin_draft_chapter_title';
  static const String _draftContentKey = 'admin_draft_chapter_content';

  @override
  void initState() {
    super.initState();
    if (widget.initialChapterToEdit != null && widget.initialNovel != null) {
      _creationMode = 2; // Edit Chapter
      _selectedExistingNovel = widget.initialNovel;
      _selectedExistingChapter = widget.initialChapterToEdit;
      _chapterNumber = widget.initialChapterToEdit!.number;
      _chapterTitleController.text = widget.initialChapterToEdit!.title;
      _contentController.text = widget.initialChapterToEdit!.content;
    } else if (widget.initialNovel != null) {
      _creationMode = 1; // Add Chapter
      _selectedExistingNovel = widget.initialNovel;
      _chapterNumber = widget.initialNovel!.chapters.length + 1;
      _restoreDraft();
    } else {
      _restoreDraft();
    }

    _chapterTitleController.addListener(_saveDraft);
    _contentController.addListener(_saveDraft);
  }

  Future<void> _restoreDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTitle = prefs.getString(_draftTitleKey);
    final savedContent = prefs.getString(_draftContentKey);
    if (!mounted) return;
    setState(() {
      if (savedTitle != null && _chapterTitleController.text.isEmpty) {
        _chapterTitleController.text = savedTitle;
      }
      if (savedContent != null && _contentController.text.isEmpty) {
        _contentController.text = savedContent;
      }
    });
  }

  Future<void> _saveDraft() async {
    if (_creationMode == 2) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_draftTitleKey, _chapterTitleController.text);
    await prefs.setString(_draftContentKey, _contentController.text);
  }

  Future<void> _clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftTitleKey);
    await prefs.remove(_draftContentKey);
  }

  @override
  void dispose() {
    _chapterTitleController.removeListener(_saveDraft);
    _contentController.removeListener(_saveDraft);
    _titleController.dispose();
    _authorController.dispose();
    _genreController.dispose();
    _synopsisController.dispose();
    _chapterTitleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );
    if (result != null && result.files.single.path != null) {
      setState(() {
        _selectedImageFile = File(result.files.single.path!);
        _selectedImageName = result.files.single.name;
      });
    }
  }

  void _onNovelSelected(Novel? novel) {
    setState(() {
      _selectedExistingNovel = novel;
      if (novel != null) {
        if (_creationMode == 1) {
          _chapterNumber = novel.chapters.length + 1;
          _chapterTitleController.clear();
          _contentController.clear();
        } else if (_creationMode == 2) {
          if (novel.chapters.isNotEmpty) {
            _selectedExistingChapter = novel.chapters.first;
            _chapterNumber = _selectedExistingChapter!.number;
            _chapterTitleController.text = _selectedExistingChapter!.title;
            _contentController.text = _selectedExistingChapter!.content;
          } else {
            _selectedExistingChapter = null;
            _chapterNumber = 1;
            _chapterTitleController.clear();
            _contentController.clear();
          }
        }
      }
    });
  }

  void _onChapterSelected(Chapter? chapter) {
    if (chapter != null) {
      setState(() {
        _selectedExistingChapter = chapter;
        _chapterNumber = chapter.number;
        _chapterTitleController.text = chapter.title;
        _contentController.text = chapter.content;
      });
    }
  }

  Future<void> _saveStory(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;

    final novelManager = Provider.of<NovelManager>(context, listen: false);

    // Offline Guard
    if (novelManager.isOfflineMode) {
      await _saveDraft();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.orange,
          content: Text('Draft saved locally — reconnect to publish.'),
        ),
      );
      return;
    }

    setState(() => _isUploading = true);

    final contentText = _contentController.text.trim();
    final chapterTitle = _chapterTitleController.text.trim().isNotEmpty
        ? _chapterTitleController.text.trim()
        : 'Chapter $_chapterNumber';

    bool success = false;

    if (_creationMode == 1) {
      // ADD NEW CHAPTER to existing novel
      if (_selectedExistingNovel == null) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a novel first')));
        return;
      }

      final targetNovel = _selectedExistingNovel!;
      final newChapter = Chapter(
        number: _chapterNumber,
        title: chapterTitle,
        content: contentText,
      );

      final updatedChapters = List<Chapter>.from(targetNovel.chapters)..add(newChapter);

      final onlineSuccess = await SupabaseService.updateNovel(
        id: targetNovel.id,
        title: targetNovel.title,
        author: targetNovel.author,
        genre: targetNovel.genre,
        synopsis: targetNovel.synopsis,
        chapters: updatedChapters,
      );

      // Always update local state for immediate reactivity across all screens & offline support
      novelManager.addChapterToNovel(targetNovel.id, newChapter);
      success = true;
      if (!onlineSuccess) {
        novelManager.setOfflineMode(true);
      }
    } else if (_creationMode == 2) {
      // EDIT EXISTING CHAPTER of novel
      if (_selectedExistingNovel == null || _selectedExistingChapter == null) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a chapter to edit')));
        return;
      }

      final targetNovel = _selectedExistingNovel!;
      final targetChapter = _selectedExistingChapter!;

      final updatedChapter = Chapter(
        number: targetChapter.number,
        title: chapterTitle,
        content: contentText,
      );

      final updatedChapters = List<Chapter>.from(targetNovel.chapters);
      final index = updatedChapters.indexWhere((c) => c.number == targetChapter.number);
      if (index != -1) {
        updatedChapters[index] = updatedChapter;
      } else {
        updatedChapters.add(updatedChapter);
      }

      final onlineSuccess = await SupabaseService.updateNovel(
        id: targetNovel.id,
        title: targetNovel.title,
        author: targetNovel.author,
        genre: targetNovel.genre,
        synopsis: targetNovel.synopsis,
        chapters: updatedChapters,
      );

      // Always update local state for immediate reactivity across all screens & offline support
      novelManager.updateChapterInNovel(
        targetNovel.id,
        targetChapter.number,
        updatedChapter,
      );
      success = true;
      if (!onlineSuccess) {
        novelManager.setOfflineMode(true);
      }
    } else {
      // CREATE BRAND NEW NOVEL
      final synopsisText = _synopsisController.text.trim();
      List<Chapter> chapters = [
        Chapter(
          number: 1,
          title: chapterTitle.isNotEmpty ? chapterTitle : 'Chapter 1: The Beginning',
          content: contentText,
        ),
      ];

      final createdNovel = await SupabaseService.uploadNovel(
        title: _titleController.text.trim(),
        author: _authorController.text.trim(),
        genre: _genreController.text.trim(),
        synopsis: synopsisText.isNotEmpty ? synopsisText : 'Novel summary',
        imageFile: _selectedImageFile,
        docFile: null,
        chapters: chapters,
      );

      if (createdNovel != null) {
        novelManager.addNovel(createdNovel);
      } else {
        // Fallback for offline mode or network issue
        final localNovel = Novel(
          id: 'local_${DateTime.now().millisecondsSinceEpoch}',
          title: _titleController.text.trim(),
          author: _authorController.text.trim(),
          genre: _genreController.text.trim(),
          imageUrl: 'https://images.unsplash.com/photo-1544716278-ca5e3f4abd8c?w=500',
          synopsis: synopsisText.isNotEmpty ? synopsisText : 'Novel summary',
          views: '0',
          chapters: chapters,
        );
        novelManager.addNovel(localNovel);
        novelManager.setOfflineMode(true);
      }
      success = true;
    }

    setState(() => _isUploading = false);

    if (!context.mounted) return;

    if (success) {
      await _clearDraft();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_creationMode == 2
              ? 'Chapter updated successfully!'
              : (_creationMode == 1 ? 'Chapter $_chapterNumber added!' : 'Novel published successfully!')),
        ),
      );
      Navigator.pop(context);
    } else {
      await _saveDraft();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ Operation failed. Draft saved locally — check network/permissions.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final novelManager = Provider.of<NovelManager>(context);
    final allNovels = novelManager.novels;
    final isOffline = novelManager.isOfflineMode;

    // Safely resolve the active selected novel from allNovels list
    Novel? activeNovel;
    if (_selectedExistingNovel != null) {
      try {
        activeNovel = allNovels.firstWhere(
              (n) =>
          n.id == _selectedExistingNovel!.id ||
              n.title.trim().toLowerCase() == _selectedExistingNovel!.title.trim().toLowerCase(),
        );
      } catch (_) {
        activeNovel = allNovels.isNotEmpty ? allNovels.first : null;
      }
    } else if (allNovels.isNotEmpty) {
      activeNovel = allNovels.first;
    }

    // Safely resolve active chapter from activeNovel's chapters
    Chapter? activeChapter;
    if (activeNovel != null && activeNovel.chapters.isNotEmpty) {
      if (_selectedExistingChapter != null) {
        try {
          activeChapter = activeNovel.chapters.firstWhere(
                (c) => c.number == _selectedExistingChapter!.number,
          );
        } catch (_) {
          activeChapter = activeNovel.chapters.first;
        }
      } else {
        activeChapter = activeNovel.chapters.first;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _creationMode == 2
              ? 'Admin: Edit Chapter'
              : (_creationMode == 1 ? 'Admin: Add New Chapter' : 'Admin: Create New Novel'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isOffline) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.wifi_off, color: Colors.orange),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Offline Mode: Publishing is paused, but your chapter draft is auto-saved locally.',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Mode Selector Segmented Toggle
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment<int>(
                        value: 0,
                        label: Text('New Novel', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        label: Text('Add Ch.', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      ButtonSegment<int>(
                        value: 2,
                        label: Text('Edit Ch.', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    selected: {_creationMode},
                    onSelectionChanged: (Set<int> newSelection) {
                      final mode = newSelection.first;
                      setState(() {
                        _creationMode = mode;
                        if ((mode == 1 || mode == 2) && allNovels.isNotEmpty) {
                          _onNovelSelected(allNovels.first);
                        }
                      });
                    },
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                        if (states.contains(WidgetState.selected)) {
                          return _creationMode == 2 ? const Color(0xFFEC4899) : const Color(0xFF6366F1);
                        }
                        return null;
                      }),
                      foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
                        if (states.contains(WidgetState.selected)) {
                          return Colors.white;
                        }
                        return null;
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // MODE 1 or 2: Novel Dropdown Selector
                if ((_creationMode == 1 || _creationMode == 2) && allNovels.isNotEmpty) ...[
                  const Text('Select Target Novel:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF6366F1))),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Novel>(
                    initialValue: activeNovel,
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: allNovels.map((novel) {
                      return DropdownMenuItem<Novel>(
                        value: novel,
                        child: Text(
                          '${novel.title} (${novel.chapters.length} Ch.)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _onNovelSelected,
                    validator: (val) => val == null ? 'Please select a novel' : null,
                  ),
                  const SizedBox(height: 16),
                ],

                // MODE 2 ONLY: Chapter Dropdown Selector
                if (_creationMode == 2 && activeNovel != null && activeNovel.chapters.isNotEmpty) ...[
                  const Text('Select Chapter to Edit:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFEC4899))),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Chapter>(
                    initialValue: activeChapter,
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: activeNovel.chapters.map((ch) {
                      return DropdownMenuItem<Chapter>(
                        value: ch,
                        child: Text(
                          'Ch. ${ch.number}: ${ch.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _onChapterSelected,
                    validator: (val) => val == null ? 'Please select a chapter to edit' : null,
                  ),
                  const SizedBox(height: 20),
                ],

                // MODE 0 ONLY: New Novel Metadata Fields
                if (_creationMode == 0) ...[
                  const Text('1. Novel Metadata', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF6366F1))),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(labelText: 'Novel Title', border: OutlineInputBorder()),
                    validator: (val) => val == null || val.isEmpty ? 'Please enter a title' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _authorController,
                    decoration: const InputDecoration(labelText: 'Author Name', border: OutlineInputBorder()),
                    validator: (val) => val == null || val.isEmpty ? 'Please enter author name' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _genreController,
                    decoration: const InputDecoration(labelText: 'Genre (e.g. Fantasy / Drama / Sci-Fi)', border: OutlineInputBorder()),
                    validator: (val) => val == null || val.isEmpty ? 'Please enter a genre' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _synopsisController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Synopsis / Teaser Summary',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) => val == null || val.isEmpty ? 'Please enter a synopsis' : null,
                  ),
                  const SizedBox(height: 16),
                  const Text('2. Cover Image', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF6366F1))),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image),
                    label: Text(_selectedImageName == null ? 'Upload Cover Image File' : 'Selected: $_selectedImageName'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 50), alignment: Alignment.centerLeft),
                  ),
                  const SizedBox(height: 20),
                ],

                // Chapter Title & Content Fields
                Text(
                  _creationMode == 2
                      ? 'Edit Chapter Content:'
                      : (_creationMode == 1 ? 'New Chapter Content:' : '3. Initial Chapter Content:'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF6366F1)),
                ),
                const SizedBox(height: 8),

                Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: TextFormField(
                        initialValue: '$_chapterNumber',
                        key: ValueKey('ch_num_$_chapterNumber'),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Ch. No.', border: OutlineInputBorder()),
                        onChanged: (val) => _chapterNumber = int.tryParse(val) ?? _chapterNumber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _chapterTitleController,
                        decoration: const InputDecoration(labelText: 'Chapter Title', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _contentController,
                  maxLines: 12,
                  decoration: const InputDecoration(
                    labelText: 'Chapter Content Text',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                    hintText: 'Type or paste your story text and paragraphs here...',
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Please enter content text' : null,
                ),

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      backgroundColor: isOffline
                          ? Colors.grey
                          : (_creationMode == 2 ? const Color(0xFFEC4899) : const Color(0xFF6366F1)),
                    ),
                    onPressed: (_isUploading || isOffline) ? null : () => _saveStory(context),
                    child: _isUploading
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text(
                      isOffline
                          ? 'Offline — Draft Saved Locally'
                          : (_creationMode == 2
                          ? 'Update Chapter ${activeChapter?.number ?? ""}'
                          : (_creationMode == 1 ? 'Publish Chapter $_chapterNumber' : 'Publish New Novel')),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}