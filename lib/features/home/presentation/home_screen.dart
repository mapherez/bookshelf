import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/services/app_settings_repository.dart';
import '../../../core/services/cover_storage_service.dart';
import '../../../core/services/connection_flow_types.dart';
import '../../../core/services/file_library_repository.dart';
import '../../../core/services/library_repository.dart';
import '../../../core/services/sync_engine.dart';
import '../../../core/services/web_library_repository.dart';
import '../../../core/widgets/book_cover_image.dart';
import '../../bookcase/presentation/bookcase_details_screen.dart';
import 'book_search_result.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.settingsRepository,
    required this.coverStorageService,
    required this.syncEngine,
    required this.connectionSession,
    this.canManageConnection = false,
    this.onConnectGoogle,
    this.onDisconnectGoogle,
  });

  final LibraryRepository repository;
  final AppSettingsRepository settingsRepository;
  final CoverStorageService coverStorageService;
  final SyncEngine syncEngine;
  final ConnectionSession connectionSession;
  final bool canManageConnection;
  final Future<ConnectionFlowResult> Function({
    required String email,
    String? displayName,
    required ConnectionImportPrompter promptForImportChoice,
  })?
  onConnectGoogle;
  final Future<void> Function()? onDisconnectGoogle;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<LibraryData> _libraryFuture;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  LibraryDisplayMode _displayMode = LibraryDisplayMode.cover;
  SyncReport? _syncReport;
  SyncSnapshot? _syncSnapshot;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _libraryFuture = widget.repository.loadLibrary();
    _loadSettings();
    _loadSyncSnapshot();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reloadLibrary() async {
    setState(() {
      _libraryFuture = widget.repository.loadLibrary();
    });
    await _loadSyncSnapshot();
  }

  Future<void> _loadSettings() async {
    final settings = await widget.settingsRepository.loadSettings();
    if (!mounted) {
      return;
    }

    setState(() {
      _displayMode = settings.displayMode;
    });
  }

  Future<void> _updateDisplayMode(LibraryDisplayMode displayMode) async {
    setState(() {
      _displayMode = displayMode;
    });

    final currentSettings = await widget.settingsRepository.loadSettings();
    await widget.settingsRepository.saveSettings(
      currentSettings.copyWith(displayMode: displayMode),
    );
  }

  Future<void> _loadSyncSnapshot() async {
    final snapshot = await widget.syncEngine.readSnapshot();
    if (!mounted) {
      return;
    }

    setState(() {
      _syncSnapshot = snapshot;
    });
  }

  Future<void> _checkSync() async {
    final report = await widget.syncEngine.checkSync();
    if (!mounted) {
      return;
    }

    setState(() {
      _syncReport = report;
    });
    await _loadSyncSnapshot();
  }

  Future<void> _runSync({
    ConflictResolution resolution = ConflictResolution.keepRemote,
  }) async {
    setState(() {
      _syncing = true;
    });

    final report = await widget.syncEngine.sync(resolution: resolution);
    if (!mounted) {
      return;
    }

    setState(() {
      _syncReport = report;
      _syncing = false;
      _libraryFuture = widget.repository.loadLibrary();
    });
    await _loadSyncSnapshot();
  }

  Future<void> _simulateRemoteChange() async {
    await widget.syncEngine.simulateRemoteChange();
    await _loadSyncSnapshot();
  }

  Future<void> _simulateRemoteBookEdit() async {
    await widget.syncEngine.simulateRemoteBookEdit();
    await _loadSyncSnapshot();
  }

  Future<void> _simulateRemoteBookDelete() async {
    await widget.syncEngine.simulateRemoteBookDelete();
    await _loadSyncSnapshot();
  }

  Future<void> _simulateRemoteShelfReorder() async {
    await widget.syncEngine.simulateRemoteShelfReorder();
    await _loadSyncSnapshot();
  }

  Future<void> _promptConnectGoogle() async {
    final onConnectGoogle = widget.onConnectGoogle;
    if (onConnectGoogle == null) {
      return;
    }

    final result = await showDialog<_GoogleConnectionFormResult>(
      context: context,
      builder: (context) => const _GoogleConnectionDialog(),
    );

    if (result == null) {
      return;
    }

    final flowResult = await onConnectGoogle(
      email: result.email,
      displayName: result.displayName,
      promptForImportChoice: _promptConnectionImportChoice,
    );
    if (!mounted) {
      return;
    }

    final message = switch (flowResult.disposition) {
      ConnectionFlowDisposition.uploadedLocalData =>
        'Local guest data was uploaded into the connected Google workspace.',
      ConnectionFlowDisposition.loadedCloudBackup =>
        'The Google Drive backup was restored into the connected workspace.',
      ConnectionFlowDisposition.connected =>
        flowResult.remoteBackupExists
            ? 'Google connected. The existing connected workspace was kept as-is.'
            : 'Google connected. You can upload local data or sync later from the connected workspace.',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<ConnectionImportChoice?> _promptConnectionImportChoice(
    ConnectionImportPrompt prompt,
  ) async {
    if (prompt.remoteBackupExists) {
      return showDialog<ConnectionImportChoice>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Google backup found'),
          content: Text(
            'A backup already exists in ${prompt.remoteLabel}. Choose whether to upload the current guest data or load the cloud backup into this connected workspace.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Keep current workspace'),
            ),
            TextButton(
              onPressed: () => Navigator.of(
                context,
              ).pop(ConnectionImportChoice.uploadLocalData),
              child: const Text('Upload local data'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(
                context,
              ).pop(ConnectionImportChoice.loadCloudBackup),
              child: const Text('Load cloud backup'),
            ),
          ],
        ),
      );
    }

    if (!prompt.guestDataExists) {
      return null;
    }

    return showDialog<ConnectionImportChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Upload guest data?'),
        content: Text(
          'No backup was found in ${prompt.remoteLabel}. Upload the current guest data so this Google account starts with the same library and settings?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(ConnectionImportChoice.uploadLocalData),
            child: const Text('Upload local data'),
          ),
        ],
      ),
    );
  }

  Future<void> _disconnectGoogle() async {
    final onDisconnectGoogle = widget.onDisconnectGoogle;
    if (onDisconnectGoogle == null) {
      return;
    }

    await onDisconnectGoogle();
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Disconnected Google. Guest data is active again.'),
      ),
    );
  }

  Future<void> _resolveConflict() async {
    final resolution = await showDialog<ConflictResolution>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolver conflito'),
        content: const Text(
          'Foram encontradas altera??es em local e remoto. Escolhe qual vers?o deve prevalecer.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(ConflictResolution.keepLocal),
            child: const Text('Manter local'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(ConflictResolution.keepRemote),
            child: const Text('Usar remoto'),
          ),
        ],
      ),
    );

    if (resolution == null) {
      return;
    }

    await _runSync(resolution: resolution);
  }

  Future<void> _createBookcase() async {
    final result = await showDialog<_BookcaseFormResult>(
      context: context,
      builder: (context) =>
          const _BookcaseDialog(title: 'Nova bookcase', actionLabel: 'Criar'),
    );

    if (result == null) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final timestamp = _now();
    final shelves = List<LibraryShelf>.generate(
      result.shelfCount,
      (index) => LibraryShelf(
        id: _generateId('shelf-$index'),
        books: const [],
        position: index,
        updatedAt: timestamp,
        lastModifiedBy: 'local-user',
      ),
    );

    final updatedLibrary = libraryData.copyWith(
      bookcases: [
        ...libraryData.bookcases,
        Bookcase(
          id: _generateId('bookcase'),
          name: result.name,
          shelves: shelves,
          updatedAt: timestamp,
          lastModifiedBy: 'local-user',
        ),
      ],
    );

    await widget.repository.saveLibrary(updatedLibrary);
    await _reloadLibrary();
  }

  Future<void> _renameBookcase(Bookcase bookcase) async {
    final result = await showDialog<_BookcaseFormResult>(
      context: context,
      builder: (context) => _BookcaseDialog(
        title: 'Renomear bookcase',
        actionLabel: 'Guardar',
        initialName: bookcase.name,
        initialShelfCount: bookcase.activeShelves.length,
        isShelfCountEnabled: false,
      ),
    );

    if (result == null) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final updatedLibrary = libraryData.copyWith(
      bookcases: libraryData.bookcases
          .map(
            (currentBookcase) => currentBookcase.id == bookcase.id
                ? currentBookcase.copyWith(
                    name: result.name,
                    updatedAt: _now(),
                    lastModifiedBy: 'local-user',
                  )
                : currentBookcase,
          )
          .toList(),
    );

    await widget.repository.saveLibrary(updatedLibrary);
    await _reloadLibrary();
  }

  Future<void> _deleteBookcase(Bookcase bookcase) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar bookcase'),
        content: Text('Queres apagar "${bookcase.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) {
      return;
    }

    final libraryData = await widget.repository.loadLibrary();
    final updatedLibrary = libraryData.copyWith(
      bookcases: libraryData.bookcases
          .map(
            (currentBookcase) => currentBookcase.id == bookcase.id
                ? currentBookcase.copyWith(
                    deletedAt: _now(),
                    updatedAt: _now(),
                    lastModifiedBy: 'local-user',
                  )
                : currentBookcase,
          )
          .toList(),
    );

    await widget.repository.saveLibrary(updatedLibrary);
    await _reloadLibrary();
  }

  Future<void> _openBookcase(Bookcase bookcase) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BookcaseDetailsScreen(
          repository: widget.repository,
          coverStorageService: widget.coverStorageService,
          bookcaseId: bookcase.id,
        ),
      ),
    );

    await _reloadLibrary();
  }

  String _generateId(String prefix) {
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}';
  }

  DateTime _now() {
    return DateTime.now().toUtc();
  }

  List<BookSearchResult> _searchBooks(LibraryData libraryData) {
    final normalizedQuery = _searchQuery.trim().toLowerCase();

    if (normalizedQuery.isEmpty) {
      return const [];
    }

    final results = <BookSearchResult>[];

    for (final bookcase in libraryData.activeBookcases) {
      for (
        var shelfIndex = 0;
        shelfIndex < bookcase.activeShelves.length;
        shelfIndex++
      ) {
        final shelf = bookcase.activeShelves[shelfIndex];

        for (final book in shelf.activeBooks) {
          final matchesTitle = book.title.toLowerCase().contains(
            normalizedQuery,
          );
          final matchesAuthor = book.author.toLowerCase().contains(
            normalizedQuery,
          );

          if (matchesTitle || matchesAuthor) {
            results.add(
              BookSearchResult(
                bookcase: bookcase,
                shelf: shelf,
                shelfIndex: shelfIndex,
                book: book,
              ),
            );
          }
        }
      }
    }

    return results;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LibraryData>(
      future: _libraryFuture,
      builder: (context, snapshot) {
        final libraryData = snapshot.data ?? LibraryData.empty();
        final searchResults = _searchBooks(libraryData);
        final repository = widget.repository;
        final libraryPathFuture = switch (repository) {
          FileLibraryRepository fileRepository =>
            fileRepository.getLibraryRootPath(),
          WebLibraryRepository webRepository =>
            webRepository.getLibraryRootPath(),
          _ => Future<String>.value('In-memory preview'),
        };

        return Scaffold(
          appBar: AppBar(title: const Text('Bookshelf'), centerTitle: false),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Personal Library Manager',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                'Base local-first pronta: dados da biblioteca, metadados de sync e storage por plataforma.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              _ConnectionSection(
                session: widget.connectionSession,
                canManageConnection: widget.canManageConnection,
                onConnectGoogle: _promptConnectGoogle,
                onDisconnectGoogle: _disconnectGoogle,
              ),
              const SizedBox(height: 16),
              FutureBuilder<String>(
                future: libraryPathFuture,
                builder: (context, pathSnapshot) {
                  final pathLabel =
                      pathSnapshot.data ?? 'A preparar armazenamento local...';

                  return Text(
                    'Storage: $pathLabel',
                    style: Theme.of(context).textTheme.bodyMedium,
                  );
                },
              ),
              const SizedBox(height: 16),
              _SyncSection(
                report: _syncReport,
                snapshot: _syncSnapshot,
                syncing: _syncing,
                onCheck: _checkSync,
                onSync: () {
                  if (_syncReport?.hasConflicts == true) {
                    _resolveConflict();
                    return;
                  }

                  _runSync();
                },
                onResolveConflict: _resolveConflict,
                onSimulateRemoteChange: _simulateRemoteChange,
                onSimulateRemoteBookEdit: _simulateRemoteBookEdit,
                onSimulateRemoteBookDelete: _simulateRemoteBookDelete,
                onSimulateRemoteShelfReorder: _simulateRemoteShelfReorder,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Pesquisar por t?tulo ou autor',
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    'Modo visual',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(width: 12),
                  SegmentedButton<LibraryDisplayMode>(
                    segments: const [
                      ButtonSegment(
                        value: LibraryDisplayMode.cover,
                        label: Text('Cover'),
                        icon: Icon(Icons.menu_book),
                      ),
                      ButtonSegment(
                        value: LibraryDisplayMode.spine,
                        label: Text('Spine'),
                        icon: Icon(Icons.view_sidebar),
                      ),
                    ],
                    selected: {_displayMode},
                    onSelectionChanged: (selection) =>
                        _updateDisplayMode(selection.first),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_searchQuery.isNotEmpty)
                _SearchResultsSection(
                  results: searchResults,
                  onOpenBookcase: (bookcase) => _openBookcase(bookcase),
                ),
              if (_searchQuery.isNotEmpty) const SizedBox(height: 24),
              if (libraryData.activeBookcases.isEmpty)
                const _EmptyLibraryState(),
              for (final bookcase in libraryData.activeBookcases)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _BookcaseCard(
                    bookcase: bookcase,
                    coverStorageService: widget.coverStorageService,
                    displayMode: _displayMode,
                    onRename: () => _renameBookcase(bookcase),
                    onDelete: () => _deleteBookcase(bookcase),
                    onOpen: () => _openBookcase(bookcase),
                  ),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _createBookcase,
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}

class _BookcaseCard extends StatelessWidget {
  const _BookcaseCard({
    required this.bookcase,
    required this.coverStorageService,
    required this.displayMode,
    required this.onRename,
    required this.onDelete,
    required this.onOpen,
  });

  final Bookcase bookcase;
  final CoverStorageService coverStorageService;
  final LibraryDisplayMode displayMode;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final totalBooks = bookcase.totalActiveBooks;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bookcase.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  PopupMenuButton<_BookcaseMenuAction>(
                    onSelected: (action) {
                      switch (action) {
                        case _BookcaseMenuAction.rename:
                          onRename();
                          break;
                        case _BookcaseMenuAction.delete:
                          onDelete();
                          break;
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _BookcaseMenuAction.rename,
                        child: Text('Renomear'),
                      ),
                      PopupMenuItem(
                        value: _BookcaseMenuAction.delete,
                        child: Text('Apagar'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${bookcase.activeShelves.length} shelves - $totalBooks books',
              ),
              const SizedBox(height: 16),
              for (
                var index = 0;
                index < bookcase.activeShelves.length;
                index++
              )
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ShelfPreview(
                    shelfIndex: index,
                    shelf: bookcase.activeShelves[index],
                    coverStorageService: coverStorageService,
                    displayMode: displayMode,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  const _EmptyLibraryState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Ainda n?o tens bookcases.'),
            SizedBox(height: 8),
            Text('Usa o bot?o + para criar a primeira.'),
          ],
        ),
      ),
    );
  }
}

class _ShelfPreview extends StatelessWidget {
  const _ShelfPreview({
    required this.shelfIndex,
    required this.shelf,
    required this.coverStorageService,
    required this.displayMode,
  });

  final int shelfIndex;
  final LibraryShelf shelf;
  final CoverStorageService coverStorageService;
  final LibraryDisplayMode displayMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.brown.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Shelf ${shelfIndex + 1}'),
          const SizedBox(height: 8),
          if (shelf.activeBooks.isEmpty)
            const Text('Sem livros')
          else if (displayMode == LibraryDisplayMode.cover)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final book in shelf.activeBooks)
                  BookCoverImage(
                    coverStorageService: coverStorageService,
                    title: book.title,
                    coverAssetId: book.coverAssetId,
                    width: 36,
                    height: 52,
                    borderRadius: 6,
                    textStyle: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
              ],
            )
          else
            Wrap(
              spacing: 4,
              runSpacing: 8,
              children: [
                for (final book in shelf.activeBooks)
                  Container(
                    width: 16,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.brown.shade400,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Text(
                        book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontSize: 8,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SearchResultsSection extends StatelessWidget {
  const _SearchResultsSection({
    required this.results,
    required this.onOpenBookcase,
  });

  final List<BookSearchResult> results;
  final ValueChanged<Bookcase> onOpenBookcase;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Sem resultados para a pesquisa atual.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Resultados', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final result in results)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(result.book.title),
                subtitle: Text(
                  '${result.book.author} ? ${result.locationLabel}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpenBookcase(result.bookcase),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionSection extends StatelessWidget {
  const _ConnectionSection({
    required this.session,
    required this.canManageConnection,
    required this.onConnectGoogle,
    required this.onDisconnectGoogle,
  });

  final ConnectionSession session;
  final bool canManageConnection;
  final Future<void> Function() onConnectGoogle;
  final Future<void> Function() onDisconnectGoogle;

  @override
  Widget build(BuildContext context) {
    final title = session.isGuest ? 'Guest mode active' : 'Google connected';
    final subtitle = session.isGuest
        ? 'Local guest data is active. Connect a Google account to switch workspaces and decide whether to upload local data or load a cloud backup.'
        : 'Active account: ${session.summaryLabel}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Google connection',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(subtitle),
            const SizedBox(height: 8),
            Text(
              canManageConnection
                  ? 'On connect, the app checks Google Drive for an existing backup and guides you through upload-local or load-cloud.'
                  : 'Connection controls are disabled in this injected preview configuration.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (session.isGuest)
                  FilledButton(
                    onPressed: canManageConnection ? onConnectGoogle : null,
                    child: const Text('Connect Google'),
                  ),
                if (session.isConnected)
                  OutlinedButton(
                    onPressed: canManageConnection ? onDisconnectGoogle : null,
                    child: const Text('Disconnect'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleConnectionDialog extends StatefulWidget {
  const _GoogleConnectionDialog();

  @override
  State<_GoogleConnectionDialog> createState() =>
      _GoogleConnectionDialogState();
}

class _GoogleConnectionDialogState extends State<_GoogleConnectionDialog> {
  late final TextEditingController _emailController;
  late final TextEditingController _displayNameController;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _displayNameController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Connect Google'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _emailController,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Google email'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _displayNameController,
            decoration: const InputDecoration(
              labelText: 'Display name (optional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final email = _emailController.text.trim();
            final displayName = _displayNameController.text.trim();
            if (email.isEmpty) {
              return;
            }

            Navigator.of(context).pop(
              _GoogleConnectionFormResult(
                email: email,
                displayName: displayName.isEmpty ? null : displayName,
              ),
            );
          },
          child: const Text('Connect'),
        ),
      ],
    );
  }
}

class _GoogleConnectionFormResult {
  const _GoogleConnectionFormResult({required this.email, this.displayName});

  final String email;
  final String? displayName;
}

class _SyncSection extends StatelessWidget {
  const _SyncSection({
    required this.report,
    required this.snapshot,
    required this.syncing,
    required this.onCheck,
    required this.onSync,
    required this.onResolveConflict,
    required this.onSimulateRemoteChange,
    required this.onSimulateRemoteBookEdit,
    required this.onSimulateRemoteBookDelete,
    required this.onSimulateRemoteShelfReorder,
  });

  final SyncReport? report;
  final SyncSnapshot? snapshot;
  final bool syncing;
  final VoidCallback onCheck;
  final VoidCallback onSync;
  final VoidCallback onResolveConflict;
  final VoidCallback onSimulateRemoteChange;
  final VoidCallback onSimulateRemoteBookEdit;
  final VoidCallback onSimulateRemoteBookDelete;
  final VoidCallback onSimulateRemoteShelfReorder;

  @override
  Widget build(BuildContext context) {
    final summary = switch (report?.outcome) {
      SyncOutcome.upToDate => 'Local e remoto j? est?o alinhados.',
      SyncOutcome.pushedLocalToRemote =>
        'N?o existia remoto. O pr?ximo sync vai publicar os dados locais.',
      SyncOutcome.pulledRemoteToLocal =>
        'Existe uma vers?o remota mais recente pronta para ser aplicada.',
      SyncOutcome.mergedAutomatically =>
        'Existem diferen?as que podem ser sincronizadas automaticamente.',
      SyncOutcome.conflict => 'H? conflitos que exigem decis?o do utilizador.',
      null => 'Sync ainda n?o verificado nesta sess?o.',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sync', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(summary),
            const SizedBox(height: 8),
            Text(
              'Local: ${_formatMetadata(snapshot?.localMetadata)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              'Remote: ${snapshot?.remoteLabel ?? 'N/A'} | ${_formatMetadata(snapshot?.remoteMetadata)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (report?.hasConflicts == true) ...[
              const SizedBox(height: 8),
              for (final conflict in report!.conflicts)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ConflictTypeChip(entityType: conflict.entityType),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _conflictTitle(conflict),
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _conflictSubtitle(conflict),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _ConflictRecommendationBanner(conflict: conflict),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _ConflictVersionCard(
                              title: 'Local',
                              value: conflict.localLabel,
                              updatedAt: conflict.localUpdatedAt,
                              color: Colors.blue.shade50,
                              borderColor: Colors.blue.shade200,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ConflictVersionCard(
                              title: 'Remoto',
                              value: conflict.remoteLabel,
                              updatedAt: conflict.remoteUpdatedAt,
                              color: Colors.green.shade50,
                              borderColor: Colors.green.shade200,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: syncing ? null : onCheck,
                  child: const Text('Verificar'),
                ),
                FilledButton(
                  onPressed: syncing ? null : onSync,
                  child: Text(syncing ? 'A sincronizar...' : 'Sincronizar'),
                ),
                if (report?.hasConflicts == true)
                  TextButton(
                    onPressed: syncing ? null : onResolveConflict,
                    child: const Text('Resolver conflito'),
                  ),
                TextButton(
                  onPressed: syncing ? null : onSimulateRemoteChange,
                  child: const Text('Simular remoto'),
                ),
                TextButton(
                  onPressed: syncing ? null : onSimulateRemoteBookEdit,
                  child: const Text('Simular livro remoto'),
                ),
                TextButton(
                  onPressed: syncing ? null : onSimulateRemoteBookDelete,
                  child: const Text('Simular delete remoto'),
                ),
                TextButton(
                  onPressed: syncing ? null : onSimulateRemoteShelfReorder,
                  child: const Text('Simular ordem shelf'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictTypeChip extends StatelessWidget {
  const _ConflictTypeChip({required this.entityType});

  final String entityType;

  @override
  Widget build(BuildContext context) {
    final label = switch (entityType) {
      'book' => 'Livro',
      'shelf' => 'Shelf',
      'bookcase' => 'Bookcase',
      _ => entityType,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _ConflictRecommendationBanner extends StatelessWidget {
  const _ConflictRecommendationBanner({required this.conflict});

  final SyncConflict conflict;

  @override
  Widget build(BuildContext context) {
    final recommendation = _recommendedSide(conflict);
    final text = switch (recommendation) {
      _ConflictSide.local =>
        'Sugest?o: manter a vers?o local, porque ? a mais recente.',
      _ConflictSide.remote =>
        'Sugest?o: usar a vers?o remota, porque ? a mais recente.',
      _ConflictSide.none =>
        'As duas vers?es parecem equivalentes. Escolhe a que fizer mais sentido.',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _ConflictVersionCard extends StatelessWidget {
  const _ConflictVersionCard({
    required this.title,
    required this.value,
    required this.updatedAt,
    required this.color,
    required this.borderColor,
  });

  final String title;
  final String value;
  final DateTime? updatedAt;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(value, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
          Text(
            'Atualizado: ${_formatShortDate(updatedAt)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

enum _ConflictSide { local, remote, none }

String _conflictTitle(SyncConflict conflict) {
  return switch (conflict.entityType) {
    'book' => 'Conflito num livro',
    'shelf' => 'Conflito numa shelf',
    'bookcase' => 'Conflito numa bookcase',
    _ => 'Conflito de sincroniza??o',
  };
}

String _conflictSubtitle(SyncConflict conflict) {
  return switch (conflict.entityType) {
    'book' => 'Os dados deste livro foram alterados em dois s?tios.',
    'shelf' => 'A ordem ou composi??o desta shelf mudou em dois s?tios.',
    'bookcase' => 'A estrutura desta bookcase mudou em dois s?tios.',
    _ => conflict.description,
  };
}

_ConflictSide _recommendedSide(SyncConflict conflict) {
  final localUpdatedAt = conflict.localUpdatedAt;
  final remoteUpdatedAt = conflict.remoteUpdatedAt;

  if (localUpdatedAt == null || remoteUpdatedAt == null) {
    return _ConflictSide.none;
  }

  if (localUpdatedAt.isAfter(remoteUpdatedAt)) {
    return _ConflictSide.local;
  }

  if (remoteUpdatedAt.isAfter(localUpdatedAt)) {
    return _ConflictSide.remote;
  }

  return _ConflictSide.none;
}

String _formatMetadata(SyncMetadata? metadata) {
  if (metadata == null) {
    return 'sem documento';
  }

  return 'status=${metadata.syncStatus.name}, pending=${metadata.pendingChanges}, '
      'local=${_formatDate(metadata.lastLocalChangeAt)}, '
      'lastSync=${_formatDate(metadata.lastSuccessfulSyncAt)}';
}

String _formatDate(DateTime? value) {
  if (value == null) {
    return 'never';
  }

  return value.toIso8601String();
}

String _formatShortDate(DateTime? value) {
  if (value == null) {
    return 'n/a';
  }

  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month ${local.year} | $hour:$minute';
}

enum _BookcaseMenuAction { rename, delete }

class _BookcaseDialog extends StatefulWidget {
  const _BookcaseDialog({
    required this.title,
    required this.actionLabel,
    this.initialName,
    this.initialShelfCount = 1,
    this.isShelfCountEnabled = true,
  });

  final String title;
  final String actionLabel;
  final String? initialName;
  final int initialShelfCount;
  final bool isShelfCountEnabled;

  @override
  State<_BookcaseDialog> createState() => _BookcaseDialogState();
}

class _BookcaseDialogState extends State<_BookcaseDialog> {
  late final TextEditingController _nameController;
  late int _shelfCount;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _shelfCount = widget.initialShelfCount;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          const SizedBox(height: 16),
          Text('N?mero de shelves: $_shelfCount'),
          Slider(
            value: _shelfCount.toDouble(),
            min: 1,
            max: 12,
            divisions: 11,
            label: '$_shelfCount',
            onChanged: widget.isShelfCountEnabled
                ? (value) {
                    setState(() {
                      _shelfCount = value.round();
                    });
                  }
                : null,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final trimmedName = _nameController.text.trim();

            if (trimmedName.isEmpty) {
              return;
            }

            Navigator.of(context).pop(
              _BookcaseFormResult(name: trimmedName, shelfCount: _shelfCount),
            );
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}

class _BookcaseFormResult {
  const _BookcaseFormResult({required this.name, required this.shelfCount});

  final String name;
  final int shelfCount;
}
