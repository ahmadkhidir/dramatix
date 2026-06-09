/// Widget tests for Slice 1.3 story screens.
///
/// Tests render states for Dashboard, My Stories, Story Detail, and
/// New Story Setup screens. Uses fake repositories to control API
/// responses without a running backend.
library;

import 'package:dramatix/core/domain/entities/character.dart';
import 'package:dramatix/core/domain/entities/dashboard.dart';
import 'package:dramatix/core/domain/entities/story.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';
import 'package:dramatix/features/stories/presentation/screens/dashboard_screen.dart';
import 'package:dramatix/features/stories/presentation/screens/my_stories_screen.dart';
import 'package:dramatix/features/stories/presentation/screens/new_story_screen.dart';
import 'package:dramatix/features/stories/presentation/screens/story_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// ── Fake Repositories ───────────────────────────────────────────────────────

class FakeStoryRepository implements StoryRepository {
  DashboardData? dashboardData;
  Story? storyData;
  StoryListResult? listResult;
  Story? createdStory;
  Exception? createError;
  Exception? getError;
  Exception? listError;

  int getDashboardCalls = 0;
  int createStoryCalls = 0;
  int listStoriesCalls = 0;
  int getStoryCalls = 0;
  int updateStoryCalls = 0;
  int deleteStoryCalls = 0;
  int duplicateStoryCalls = 0;
  String? lastCreatedTitle;

  @override
  Future<DashboardData> getDashboard() async {
    getDashboardCalls++;
    return dashboardData ?? _emptyDashboard();
  }

  @override
  Future<Story> createStory({
    required String title,
    String premise = '',
    String? genre,
    String? audience,
    String? dialogueStyle,
    String modelSelection = 'Spotlight',
    String aspectRatio = '9:16',
    String language = 'en',
  }) async {
    createStoryCalls++;
    lastCreatedTitle = title;
    if (createError != null) throw createError!;
    return createdStory ?? _draftStory(title: title);
  }

  @override
  Future<StoryListResult> listStories({
    String? status,
    String? search,
    String sortBy = 'updated_at',
    bool sortDesc = true,
    int limit = 50,
    int offset = 0,
  }) async {
    listStoriesCalls++;
    if (listError != null) throw listError!;
    return listResult ??
        const StoryListResult(stories: [], total: 0, limit: 50, offset: 0);
  }

  @override
  Future<Story?> getStory(String storyId) async {
    getStoryCalls++;
    if (getError != null) throw getError!;
    return storyData;
  }

  @override
  Future<Story> updateStory(
    String storyId, {
    String? title,
    String? premise,
    String? genre,
    String? audience,
    String? dialogueStyle,
    String? modelSelection,
    String? aspectRatio,
    String? language,
    String? coverImageUrl,
  }) async {
    updateStoryCalls++;
    return storyData ?? _draftStory(title: title ?? 'Updated');
  }

  @override
  Future<void> deleteStory(String storyId) async {
    deleteStoryCalls++;
  }

  @override
  Future<Story> duplicateStory(String storyId) async {
    duplicateStoryCalls++;
    return storyData ?? _draftStory(title: 'Copy');
  }

  @override
  Future<Story> uploadCoverImage(String storyId, String filePath) async {
    return storyData ?? _draftStory(title: 'Cover Story');
  }

  @override
  Future<Story> generateCoverImage(String storyId) async {
    return storyData ?? _draftStory(title: 'Generated Cover');
  }

  static DashboardData _emptyDashboard() => const DashboardData(
        displayName: 'Director',
        creditBalance: 3,
        storyCount: 0,
        recentStories: [],
        templates: [],
      );

  static Story _draftStory({required String title}) => Story(
        storyId: 'test-1',
        userId: 'u1',
        title: title,
        status: StoryStatus.draft,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
}

class FakeCharacterRepository implements CharacterRepository {
  List<Character>? characters;
  Exception? listError;
  int listByStoryCalls = 0;
  int listCastLibraryCalls = 0;

  @override
  Future<List<Character>> listByStory(String storyId) async {
    listByStoryCalls++;
    if (listError != null) throw listError!;
    return characters ?? [];
  }

  @override
  Future<Character> createCharacter({
    required String name,
    String? storyId,
    String? role,
    Map<String, dynamic>? visualAttributes,
    Map<String, dynamic>? voiceAttributes,
    List<String>? personalityTraits,
    Map<String, dynamic>? speechPatterns,
    List<dynamic>? relationships,
    bool isCastMember = false,
  }) async {
    return Character(
      characterId: 'new-char',
      userId: 'u1',
      name: name,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<Character?> getCharacter(String characterId) async => null;

  @override
  Future<CharacterListResult> listCastLibrary({
    String? search,
    String sortBy = 'updated_at',
    bool sortDesc = true,
    int limit = 50,
    int offset = 0,
  }) async {
    listCastLibraryCalls++;
    return const CharacterListResult(characters: [], total: 0, limit: 50, offset: 0);
  }

  @override
  Future<Character> updateCharacter(
    String characterId, {
    String? name,
    String? role,
    Map<String, dynamic>? visualAttributes,
    Map<String, dynamic>? voiceAttributes,
    List<String>? personalityTraits,
    Map<String, dynamic>? speechPatterns,
    List<dynamic>? relationships,
    bool? isCastMember,
  }) async {
    return Character(
      characterId: characterId,
      userId: 'u1',
      name: name ?? '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteCharacter(String characterId) async {}

  @override
  Future<CharacterRef> addReferenceImage({
    required String characterId,
    required String imageUrl,
    String imageType = 'portrait',
    String generatedBy = 'user_uploaded',
  }) async {
    return CharacterRef(
      refId: 'ref-1',
      characterId: characterId,
      imageUrl: imageUrl,
      imageType: imageType,
      generatedBy: generatedBy,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<void> removeReferenceImage({
    required String characterId,
    required String refId,
  }) async {}

  @override
  Future<CharacterRef> uploadReferenceImage({
    required String characterId,
    required String filePath,
    String imageType = 'portrait',
  }) async {
    return CharacterRef(
      refId: 'ref-upload',
      characterId: characterId,
      imageUrl: 'https://example.com/ref.png',
      imageType: imageType,
      generatedBy: 'user_uploaded',
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<CharacterRef> generateReferenceImage({
    required String characterId,
    String imageType = 'portrait',
  }) async {
    return CharacterRef(
      refId: 'ref-gen',
      characterId: characterId,
      imageUrl: '',
      imageType: imageType,
      generatedBy: 'system_generated',
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<List<Character>> generateCharacters({
    required String storyId,
    int count = 2,
  }) async {
    return [];
  }
}

// ── Test Helpers ────────────────────────────────────────────────────────────

Widget wrapStoryScreen({
  required FakeStoryRepository storyRepo,
  FakeCharacterRepository? charRepo,
  required Widget child,
}) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<StoryRepository>.value(value: storyRepo),
      RepositoryProvider<CharacterRepository>.value(
        value: charRepo ?? FakeCharacterRepository(),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, __) => child),
          GoRoute(
            path: '/story/new',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/story/:id',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/story/:storyId/characters',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/story/:storyId/scenes',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/credits',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/cast-library',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/stories',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/character/:id',
            builder: (_, __) => const Placeholder(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const Placeholder(),
          ),
        ],
      ),
    ),
  );
}

DashboardData _populatedDashboard() {
  final now = DateTime.now();
  return DashboardData(
    displayName: 'Director',
    creditBalance: 10,
    storyCount: 1,
    recentStories: [
      RecentStory(
        storyId: 's1',
        title: 'The Confrontation',
        status: StoryStatus.draft,
        updatedAt: now,
      ),
    ],
    templates: [
      const TemplateCard(
        id: 't1',
        title: 'Template A',
        genre: 'Drama',
        castCount: 2,
        sceneCount: 1,
        estimatedCredits: 1,
        coverEmoji: '\u2615',
      ),
      const TemplateCard(
        id: 't2',
        title: 'Template B',
        genre: 'Comedy',
        castCount: 2,
        sceneCount: 1,
        estimatedCredits: 1,
        coverEmoji: '\uD83C\uDFAD',
      ),
    ],
  );
}

// ── Tests ───────────────────────────────────────────────────────────────────

void main() {
  late FakeStoryRepository storyRepo;
  late FakeCharacterRepository charRepo;

  setUp(() {
    storyRepo = FakeStoryRepository();
    charRepo = FakeCharacterRepository();
  });

  // ──────────────────────────────────────────────────────────────────────────
  // DashboardScreen
  // ──────────────────────────────────────────────────────────────────────────

  group('DashboardScreen', () {
    testWidgets('renders New Story CTA while loading', (tester) async {
      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const DashboardScreen(),
        ),
      );
      expect(find.text('New Story'), findsOneWidget);
    });

    testWidgets('renders welcome message and sections when populated',
        (tester) async {
      storyRepo.dashboardData = _populatedDashboard();

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome back, Director'), findsOneWidget);
      expect(find.text('Recent Stories'), findsOneWidget);
      expect(find.text('Quick Start'), findsOneWidget);
      expect(find.text('The Confrontation'), findsOneWidget);
      expect(find.text('Template A'), findsOneWidget);

      // "Your Cast" and cast empty state may be scrolled out of view
      // — scroll down to find them
      await tester.scrollUntilVisible(
        find.text('Your Cast'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Your Cast'), findsOneWidget);
    });

    testWidgets('renders empty cast message', (tester) async {
      storyRepo.dashboardData = _populatedDashboard();

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to cast section
      await tester.scrollUntilVisible(
        find.text('Your Cast'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No characters in your cast library yet'),
        findsOneWidget,
      );
    });

    testWidgets('renders empty state when no stories', (tester) async {
      storyRepo.dashboardData = const DashboardData(
        displayName: 'NewUser',
        creditBalance: 3,
        storyCount: 0,
        recentStories: [],
        templates: [],
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cast your first characters'), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // MyStoriesScreen
  // ──────────────────────────────────────────────────────────────────────────

  group('MyStoriesScreen', () {
    testWidgets('renders filter chips and search bar', (tester) async {
      storyRepo.listResult = const StoryListResult(
        stories: [],
        total: 0,
        limit: 50,
        offset: 0,
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const MyStoriesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all six filter chips including Planning
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Drafts'), findsOneWidget);
      expect(find.text('Planning'), findsOneWidget);
      expect(find.text('Generating'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
    });

    testWidgets('renders empty state when no stories', (tester) async {
      storyRepo.listResult = const StoryListResult(
        stories: [],
        total: 0,
        limit: 50,
        offset: 0,
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const MyStoriesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No stories yet. Ready to direct your first scene?'),
        findsOneWidget,
      );
    });

    testWidgets('renders story cards when populated', (tester) async {
      storyRepo.listResult = StoryListResult(
        stories: [
          Story(
            storyId: 's1',
            userId: 'u1',
            title: 'Story One',
            status: StoryStatus.draft,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          Story(
            storyId: 's2',
            userId: 'u1',
            title: 'Story Two',
            status: StoryStatus.completed,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ],
        total: 2,
        limit: 50,
        offset: 0,
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const MyStoriesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Story One'), findsOneWidget);
      expect(find.text('Story Two'), findsOneWidget);
    });

    testWidgets('filtered empty shows clear-filters message', (tester) async {
      storyRepo.listResult = const StoryListResult(
        stories: [],
        total: 0,
        limit: 50,
        offset: 0,
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const MyStoriesScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Planning filter
      await tester.tap(find.text('Planning'));
      await tester.pumpAndSettle();

      expect(find.text('No stories match this filter.'), findsOneWidget);
      expect(find.text('Clear Filters'), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // NewStoryScreen
  // ──────────────────────────────────────────────────────────────────────────

  group('NewStoryScreen', () {
    testWidgets('renders all form fields', (tester) async {
      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const NewStoryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Top fields visible without scrolling
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Premise'), findsOneWidget);
      expect(find.text('Genre'), findsOneWidget);
      expect(find.text('Audience'), findsOneWidget);

      // Scroll to see bottom fields
      await tester.scrollUntilVisible(
        find.text('Language'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Dialogue Style'), findsOneWidget);
      expect(find.text('AI Model'), findsOneWidget);
      expect(find.text('Aspect Ratio'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);

      // Scroll to button
      await tester.scrollUntilVisible(
        find.text('Create Story'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Create Story'), findsOneWidget);
    });

    testWidgets('prevents submit when title is empty', (tester) async {
      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const NewStoryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to the Create Story button
      await tester.scrollUntilVisible(
        find.text('Create Story'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Tap submit with empty title — validation should block API call
      await tester.tap(find.text('Create Story'));
      await tester.pumpAndSettle();

      // Verification: no API call was made (validation blocked it)
      expect(storyRepo.createStoryCalls, 0);
    });

    testWidgets('creates story on valid submit', (tester) async {
      storyRepo.createdStory = Story(
        storyId: 'new-1',
        userId: 'u1',
        title: 'My New Story',
        status: StoryStatus.draft,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          child: const NewStoryScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final titleField = find.byType(TextFormField).first;
      await tester.enterText(titleField, 'My New Story');
      await tester.pumpAndSettle();

      // Scroll to the Create Story button
      await tester.scrollUntilVisible(
        find.text('Create Story'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Story'));
      await tester.pumpAndSettle();

      expect(storyRepo.createStoryCalls, 1);
      expect(storyRepo.lastCreatedTitle, 'My New Story');
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // StoryDetailScreen
  // ──────────────────────────────────────────────────────────────────────────

  group('StoryDetailScreen', () {
    testWidgets('renders not-found message when story is null',
        (tester) async {
      storyRepo.storyData = null;

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          charRepo: charRepo,
          child: const StoryDetailScreen(storyId: 's1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Story not found. It may have been deleted.'),
        findsOneWidget,
      );
    });

    testWidgets('renders draft story with action chips', (tester) async {
      storyRepo.storyData = Story(
        storyId: 's1',
        userId: 'u1',
        title: 'Test Story',
        premise: 'A tale of two cities.',
        genre: 'Drama',
        audience: 'Adults',
        dialogueStyle: 'dramatic',
        modelSelection: 'Spotlight',
        aspectRatio: '16:9',
        language: 'en',
        status: StoryStatus.draft,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      charRepo.characters = [];

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          charRepo: charRepo,
          child: const StoryDetailScreen(storyId: 's1'),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar and body both show "Test Story" — find at least one
      expect(find.text('Test Story'), findsAtLeast(1));
      expect(find.text('Edit Story'), findsOneWidget);
      expect(find.text('Cast Characters'), findsOneWidget);
      expect(find.text('Generate Cast'), findsOneWidget);
      expect(find.text('Plan Scenes'), findsOneWidget);
      expect(find.text('Duplicate'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Scroll down to find premise
      await tester.scrollUntilVisible(
        find.text('A tale of two cities.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('A tale of two cities.'), findsOneWidget);
    });

    testWidgets('renders character names in cast section', (tester) async {
      storyRepo.storyData = Story(
        storyId: 's1',
        userId: 'u1',
        title: 'Cast Story',
        status: StoryStatus.draft,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      charRepo.characters = [
        Character(
          characterId: 'c1',
          userId: 'u1',
          storyId: 's1',
          name: 'Hero',
          role: 'protagonist',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      await tester.pumpWidget(
        wrapStoryScreen(
          storyRepo: storyRepo,
          charRepo: charRepo,
          child: const StoryDetailScreen(storyId: 's1'),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to the cast section
      await tester.scrollUntilVisible(
        find.text('Cast'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Hero'), findsOneWidget);
    });
  });
}
