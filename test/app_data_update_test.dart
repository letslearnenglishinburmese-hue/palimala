import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:palimala/app_data.dart';
import 'package:palimala/services/dataset_file_cache_io.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _manifestUri = 'https://example.invalid/pali_data_manifest.json';
const _lessonUri = 'https://example.invalid/pali_data/new_words.json';
const _lessonJson =
    '{"id":"new_words","titleMm":"စကားလုံးအသစ်","titleEn":"New Words",'
    '"icon":"menu_book_rounded","subCategories":[]}';
const _storyDatasetJson =
    '{"titleMm":"စမ်းသပ်ပုံပြင်များ","titleEn":"Test Stories",'
    '"icon":"menu_book_rounded","subCategories":['
    '{"contentType":"story","schemaVersion":1,'
    '"titleMm":"စမ်းသပ်ပုံပြင်","titleEn":"Test Story",'
    '"storyList":[{"paliMm":"တေသ္ဋ်-ဝါကျံ ဧကံ။",'
    '"paliRoman":"Tesṭa-vākyaṃ ekaṃ.",'
    '"translateMm":"ဤသည် စမ်းသပ်ရန် ဖန်တီးထားသော စာကြောင်းဖြစ်သည်။",'
    '"translateEn":"This sentence was created only for testing."}]}]}';

String _manifest({String? hash, String id = 'new_words'}) => jsonEncode({
  'version': '2099-01-01T00:00:00.000Z',
  'datasets': [
    {
      'id': id,
      'titleMm': 'စကားလုံးအသစ်',
      'titleEn': 'New Words',
      'icon': 'menu_book_rounded',
      'asset': 'assets/pali_data/$id.json',
      'url': _lessonUri,
      'sha256': hash ?? List.filled(64, 'a').join(),
      'bytes': 1,
    },
  ],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('keeps bundled lesson categories available when offline', () async {
    final categories = await AppDataRepository.loadBundled();

    expect(categories, isNotEmpty);
    expect(
      categories.map((category) => category.id),
      containsAll(['nouns', 'verbs', 'adjectives', 'adverbs', 'particles']),
    );
  });

  test('falls back to bundled manifest on invalid remote manifest', () async {
    await AppDataRepository.loadBundled();
    final invalidManifest = http.Response('{bad json', 200);

    await expectLater(
      AppDataRepository.checkForUpdates(
        client: MockClient((_) async => invalidManifest),
        manifestUri: Uri.parse(_manifestUri),
      ),
      throwsA(isA<DataUpdateException>()),
    );

    expect(AppDataRepository.categories, isNotEmpty);
  });

  test('falls back to bundled manifest after a network timeout', () async {
    await AppDataRepository.loadBundled();

    await expectLater(
      AppDataRepository.checkForUpdates(
        client: MockClient((_) => Completer<http.Response>().future),
        manifestUri: Uri.parse(_manifestUri),
        timeout: const Duration(milliseconds: 1),
      ),
      throwsA(isA<DataUpdateException>()),
    );

    expect(AppDataRepository.categories, isNotEmpty);
  });

  test(
    'rejects a downloaded lesson whose SHA-256 differs from manifest',
    () async {
      await AppDataRepository.loadBundled();
      await AppDataRepository.checkForUpdates(
        client: MockClient(
          (_) async => http.Response.bytes(utf8.encode(_manifest()), 200),
        ),
        manifestUri: Uri.parse(_manifestUri),
      );
      final dataset = AppDataRepository.datasets.single;

      await expectLater(
        AppDataRepository.downloadDataset(
          dataset,
          client: MockClient(
            (_) async => http.Response.bytes(utf8.encode(_lessonJson), 200),
          ),
        ),
        throwsA(
          isA<DataUpdateException>().having(
            (error) => error.message,
            'message',
            contains('SHA-256'),
          ),
        ),
      );
      expect(AppDataRepository.categories, isEmpty);
    },
  );

  test(
    'downloads a verified new lesson and restores it offline from cache',
    () async {
      final bytes = utf8.encode(_lessonJson);
      final digest = sha256.convert(bytes).toString();
      final manifest = _manifest(hash: digest);

      await AppDataRepository.loadBundled();
      final onlineClient = MockClient((request) async {
        if (request.url.path.endsWith('pali_data_manifest.json')) {
          return http.Response.bytes(utf8.encode(manifest), 200);
        }
        return http.Response.bytes(Uint8List.fromList(bytes), 200);
      });
      await AppDataRepository.checkForUpdates(
        client: onlineClient,
        manifestUri: Uri.parse(_manifestUri),
      );
      expect(AppDataRepository.datasets.single.id, 'new_words');
      expect(
        await AppDataRepository.downloadDataset(
          AppDataRepository.datasets.single,
          client: onlineClient,
        ),
        isTrue,
      );
      expect(AppDataRepository.categories.single.titleEn, 'New Words');

      final offlineClient = MockClient(
        (_) => throw http.ClientException('offline'),
      );
      await AppDataRepository.load(
        client: offlineClient,
        manifestUri: Uri.parse(_manifestUri),
        timeout: const Duration(milliseconds: 10),
      );
      await expectLater(
        AppDataRepository.checkForUpdates(
          client: offlineClient,
          manifestUri: Uri.parse(_manifestUri),
          timeout: const Duration(milliseconds: 10),
        ),
        throwsA(isA<DataUpdateException>()),
      );

      expect(
        AppDataRepository.categories.any(
          (category) => category.id == 'new_words',
        ),
        isTrue,
      );
    },
  );

  test('downloads and reopens a cached story lesson offline', () async {
    final bytes = utf8.encode(_storyDatasetJson);
    final digest = sha256.convert(bytes).toString();
    final manifest = _manifest(hash: digest, id: 'pali_stories');
    final online = MockClient((request) async {
      if (request.url.path.endsWith('pali_data_manifest.json')) {
        return http.Response.bytes(utf8.encode(manifest), 200);
      }
      return http.Response.bytes(Uint8List.fromList(bytes), 200);
    });

    await AppDataRepository.loadBundled();
    await AppDataRepository.checkForUpdates(
      client: online,
      manifestUri: Uri.parse(_manifestUri),
    );
    final dataset = AppDataRepository.datasets.single;
    expect(dataset.id, 'pali_stories');
    expect(
      await AppDataRepository.downloadDataset(dataset, client: online),
      isTrue,
    );
    expect(
      AppDataRepository
          .categories
          .single
          .subCategories
          .single
          .story!
          .sentences
          .single
          .translateEn,
      'This sentence was created only for testing.',
    );

    final offline = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    await AppDataRepository.load(
      client: offline,
      manifestUri: Uri.parse(_manifestUri),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      AppDataRepository.checkForUpdates(
        client: offline,
        manifestUri: Uri.parse(_manifestUri),
        timeout: const Duration(milliseconds: 10),
      ),
      throwsA(isA<DataUpdateException>()),
    );
    final cached = AppDataRepository.categories.single.subCategories.single;
    expect(cached.story!.sentences.single.paliMm, 'တေသ္ဋ်-ဝါကျံ ဧကံ။');
    expect(
      cached.story!.sentences.single.translateEn,
      'This sentence was created only for testing.',
    );
  });

  test('persists downloaded datasets and marks them upToDate across app restarts', () async {
    final bytes = utf8.encode(_storyDatasetJson);
    final digest = sha256.convert(bytes).toString();
    final manifest = _manifest(hash: digest, id: 'pali_stories');
    final online = MockClient((request) async {
      if (request.url.path.endsWith('pali_data_manifest.json')) {
        return http.Response.bytes(utf8.encode(manifest), 200);
      }
      return http.Response.bytes(Uint8List.fromList(bytes), 200);
    });

    await AppDataRepository.loadBundled();
    await AppDataRepository.checkForUpdates(
      client: online,
      manifestUri: Uri.parse(_manifestUri),
    );
    final dataset = AppDataRepository.datasets.single;
    expect(dataset.id, 'pali_stories');
    expect(await AppDataRepository.downloadDataset(dataset, client: online), isTrue);
    expect(AppDataRepository.statusOf(dataset), DatasetStatus.upToDate);
    expect(AppDataRepository.hasDownloadedCopy(dataset), isTrue);

    // Simulate app restart completely offline
    final offline = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    await AppDataRepository.load(
      client: offline,
      manifestUri: Uri.parse(_manifestUri),
      timeout: const Duration(milliseconds: 10),
    );

    final restartedDataset = AppDataRepository.datasets.single;
    expect(restartedDataset.id, 'pali_stories');
    expect(AppDataRepository.statusOf(restartedDataset), DatasetStatus.upToDate);
    expect(AppDataRepository.hasDownloadedCopy(restartedDataset), isTrue);
  });

  test(
    'persists large (>64KB) datasets via file cache instead of SharedPreferences',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('palimala_cache_');
      DatasetFileCache.testDirectoryOverride = tempDir;
      addTearDown(() async {
        DatasetFileCache.testDirectoryOverride = null;
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final largeItems = List.generate(
        350,
        (i) => {
          'paliMm': 'အဟံ ပါဠိဘာသံ ဥဂ္ဂဏှာမိ ($i)။',
          'paliRoman': 'Ahaṃ pāḷibhāsaṃ uggaṇhāmi ($i).',
          'translateMm': 'ငါသည် ပါဠိဘာသာကို သင်ယူ၏ ($i)။',
          'translateEn': 'I learn the Pāḷi language ($i).',
        },
      );
      final largeDatasetJson = jsonEncode({
        'titleMm': 'ပါဠိဝါကျရေးနည်း',
        'titleEn': 'Pāḷi Sentence Writing',
        'icon': 'school_rounded',
        'subCategories': [
          {
            'titleMm': 'ပထမပိုင်း (၁)',
            'titleEn': 'Part 1 (1)',
            'vocabList': largeItems,
          },
        ],
      });
      final bytes = utf8.encode(largeDatasetJson);
      expect(bytes.length, greaterThan(65535));
      final digest = sha256.convert(bytes).toString();
      final manifest = _manifest(hash: digest, id: 'pali_sentence_writing');

      final online = MockClient((request) async {
        if (request.url.path.endsWith('pali_data_manifest.json')) {
          return http.Response.bytes(utf8.encode(manifest), 200);
        }
        return http.Response.bytes(Uint8List.fromList(bytes), 200);
      });

      await AppDataRepository.loadBundled();
      await AppDataRepository.checkForUpdates(
        client: online,
        manifestUri: Uri.parse(_manifestUri),
      );
      final dataset = AppDataRepository.datasets.single;
      expect(
        await AppDataRepository.downloadDataset(dataset, client: online),
        isTrue,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pali_dataset_json_pali_sentence_writing'), isNull);
      expect(
        File('${tempDir.path}/pali_datasets/pali_sentence_writing.json')
            .existsSync(),
        isTrue,
      );

      // Simulate app restart and confirm it loads from the file cache as upToDate.
      await AppDataRepository.load(
        client: online,
        manifestUri: Uri.parse(_manifestUri),
      );
      final restarted = AppDataRepository.datasets.single;
      expect(AppDataRepository.statusOf(restarted), DatasetStatus.upToDate);
      expect(AppDataRepository.hasDownloadedCopy(restarted), isTrue);
      expect(
        AppDataRepository.categories.single.subCategories.single.vocabList,
        hasLength(350),
      );
    },
  );
}
