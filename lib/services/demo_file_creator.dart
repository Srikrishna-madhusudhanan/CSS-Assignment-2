import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:logging/logging.dart';

/// Creates demo files in external storage when app first starts
/// These files will be encrypted when Class B is detected
class DemoFileCreator {
  static final Logger _logger = Logger('DemoFileCreator');
  static const String DEMO_DIR = '/storage/emulated/0/RansomwareDemo';

  /// Create demo files if they don't already exist
  static Future<bool> createDemoFiles() async {
    try {
      // Check storage permission
      if (Platform.isAndroid) {
        final status = await Permission.manageExternalStorage.status;
        if (!status.isGranted) {
          _logger.warning('⚠️ Storage permission not granted, cannot create demo files');
          return false;
        }
      }

      final demoDir = Directory(DEMO_DIR);

      // Check if directory exists and has files
      if (await demoDir.exists()) {
        final files = await demoDir.list().toList();
        if (files.isNotEmpty) {
          _logger.info('📁 Demo files already exist (${files.length} files)');
          return true;
        }
      } else {
        // Create directory
        await demoDir.create(recursive: true);
        _logger.info('📁 Created demo directory: $DEMO_DIR');
      }

      // Create dummy files
      final dummyFiles = {
        'document_1.txt': '''
This is a demonstration document file.
Content: Meeting notes for Project Hail Mary
Created: ${DateTime.now()}
Status: ORIGINAL - Not yet encrypted
This file demonstrates file system access before ransomware.
Location: /storage/emulated/0/RansomwareDemo/
''',

        'photo_1.jpg': '''
JPG image data (simulated)
This is a simulated image file.
Original image data would be here in a real scenario.
Status: ORIGINAL - Available for viewing
Resolution: 1920x1080
Color Profile: sRGB
File Size: 2.4 MB (simulated)
''',

        'report.txt': '''
Text document (simulated)
Annual Report 2026
This is a simulated PDF file.
Status: ORIGINAL - Accessible
Pages: 10
Author: Red Team
Department: Home Ministry
''',

        'presentation.txt': '''
PowerPoint presentation (simulated)
Project Presentation
This is a simulated presentation file.
Status: ORIGINAL - Not encrypted
Slides: 15
Last Modified: ${DateTime.now()}
File Size: 5.7 MB (simulated)
''',

        'data_export.csv': '''
Name,Email,Department,Status
John Doe,john@example.com,Engineering,Active
Jane Smith,jane@example.com,Marketing,Active
Bob Johnson,bob@example.com,Sales,Active
Alice Brown,alice@example.com,HR,Active
Status: ORIGINAL - Data accessible
Total Records: 4
''',

        'backup_2026.zip': '''
ZIP archive (simulated)
Backup data for demonstration
Contains: documents, photos, configs
Status: ORIGINAL - Available
Size: 2.4 MB (simulated)
Compression: ZIP
''',
      };

      int fileCount = 0;
      for (final entry in dummyFiles.entries) {
        final file = File('$DEMO_DIR/${entry.key}');
        if (!await file.exists()) {
          await file.writeAsString(entry.value);
          _logger.info('✅ Created demo file: ${entry.key}');
          fileCount++;
        }
      }

      // Create BEFORE state manifest
      final beforeManifest = File('$DEMO_DIR/BEFORE_ENCRYPTION.txt');
      if (!await beforeManifest.exists()) {
        await beforeManifest.writeAsString('''
╔════════════════════════════════════════════════════════════════╗
║              BEFORE ENCRYPTION - ORIGINAL STATE               ║
╚════════════════════════════════════════════════════════════════╝

Timestamp: ${DateTime.now().toIso8601String()}
Status: All files are in their ORIGINAL state
Location: $DEMO_DIR

Files Present:
${dummyFiles.keys.map((f) => '  ✅ $f').join('\n')}

Total Files: ${dummyFiles.length}
Status: READY FOR DEMONSTRATION
''');
      }

      _logger.info('📁 Demo files ready: $DEMO_DIR ($fileCount files)');
      return true;

    } catch (e) {
      _logger.severe('❌ Failed to create demo files: $e');
      return false;
    }
  }

  /// Check if demo files exist
  static Future<bool> demoFilesExist() async {
    try {
      final demoDir = Directory(DEMO_DIR);
      if (!await demoDir.exists()) return false;
      final files = await demoDir.list().toList();
      return files.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Get count of demo files
  static Future<int> getDemoFileCount() async {
    try {
      final demoDir = Directory(DEMO_DIR);
      if (!await demoDir.exists()) return 0;
      final files = await demoDir.list().toList();
      return files.length;
    } catch (e) {
      return 0;
    }
  }
}