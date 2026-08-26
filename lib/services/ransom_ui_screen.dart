import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:logging/logging.dart';

/// Ransom UI Screen - Shows the ransom note and handles payment
class RansomUIScreen extends StatefulWidget {
  final VoidCallback onPaymentComplete;
  final VoidCallback onExit;
  final Map<String, dynamic>? initialStats;

  const RansomUIScreen({
    Key? key,
    required this.onPaymentComplete,
    required this.onExit,
    this.initialStats,
  }) : super(key: key);

  @override
  State<RansomUIScreen> createState() => _RansomUIScreenState();
}

class _RansomUIScreenState extends State<RansomUIScreen> {
  static final Logger _logger = Logger('RansomUIScreen');
  late WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _setupWebView();
  }

  void _setupWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) {
            setState(() => _isLoading = false);
            _logger.info('✅ Ransom UI loaded');

            // Load the HTML content
            if (widget.initialStats != null) {
              final files = widget.initialStats!['files'] ?? 0;
              final size = widget.initialStats!['size'] ?? 0;
              _controller.runJavaScript('''
              window.encryptionComplete({ 
                total_files: $files, 
                total_size: $size 
              });
            ''');
            }
          },
          onWebResourceError: (error) {
            _logger.severe('❌ WebView error: ${error.description}');
            setState(() => _isLoading = false);
          },
        ),
      )
      ..addJavaScriptChannel(
        'ransomAction',
        onMessageReceived: (JavaScriptMessage message) {
          _handleJavaScriptMessage(message);
        },
      );

    _controller.loadHtmlString(_buildRansomHTML());
  }

  /// Build the ransom UI HTML
  String _buildRansomHTML() {
    return '''
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>⚠️ RANSOMWARE DEMONSTRATION</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            background: #0a0a0a;
            color: #fff;
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            min-height: 100vh;
            display: flex;
            justify-content: center;
            align-items: center;
            padding: 16px;
        }
        .container {
            max-width: 500px;
            width: 100%;
            background: linear-gradient(145deg, #1a1a1a, #0d0d0d);
            border: 2px solid #ff000066;
            border-radius: 24px;
            padding: 32px 24px;
            box-shadow: 0 0 60px rgba(255,0,0,0.15);
        }
        .header { text-align: center; margin-bottom: 24px; }
        .lock-icon { font-size: 72px; display: block; margin-bottom: 12px; animation: pulse 2s ease-in-out infinite; }
        @keyframes pulse { 0%, 100% { transform: scale(1); } 50% { transform: scale(1.05); } }
        h1 { color: #ff0000; font-size: 26px; font-weight: 800; text-transform: uppercase; letter-spacing: 1.5px; }
        .subtitle { color: #ff4444; font-size: 13px; margin-top: 6px; letter-spacing: 2px; font-weight: 600; }
        .divider { border: none; height: 1px; background: linear-gradient(to right, transparent, #ff000066, transparent); margin: 20px 0; }
        .info-box { background: rgba(255,0,0,0.05); padding: 18px; border-radius: 14px; border-left: 4px solid #ff0000; margin-bottom: 20px; }
        .info-box p { color: #ccc; line-height: 1.7; font-size: 14px; }
        .info-box .highlight { color: #ff0000; font-weight: 700; }
        .timer-section { text-align: center; padding: 20px; background: rgba(255,0,0,0.03); border-radius: 14px; margin: 16px 0; border: 1px solid rgba(255,0,0,0.1); }
        .timer { font-size: 52px; font-weight: 700; color: #ff0000; letter-spacing: 4px; font-family: 'Courier New', monospace; text-shadow: 0 0 20px rgba(255,0,0,0.3); }
        .timer-label { color: #666; font-size: 11px; text-transform: uppercase; letter-spacing: 2px; margin-top: 6px; }
        .stats-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; margin: 16px 0; }
        .stat-box { background: rgba(255,255,255,0.03); padding: 14px; border-radius: 12px; text-align: center; border: 1px solid rgba(255,255,255,0.05); }
        .stat-box .number { font-size: 22px; font-weight: 700; color: #fff; }
        .stat-box .label { font-size: 11px; color: #666; margin-top: 4px; text-transform: uppercase; letter-spacing: 0.5px; }
        .button-group { display: flex; flex-direction: column; gap: 12px; margin-top: 20px; }
        .btn-pay { padding: 18px; background: linear-gradient(145deg, #ff0000, #cc0000); color: white; border: none; border-radius: 14px; font-size: 18px; font-weight: 700; cursor: pointer; text-transform: uppercase; letter-spacing: 1px; transition: all 0.3s ease; box-shadow: 0 4px 20px rgba(255,0,0,0.3); }
        .btn-pay:hover:not(:disabled) { transform: translateY(-2px); box-shadow: 0 6px 30px rgba(255,0,0,0.4); }
        .btn-pay:disabled { background: #440000; cursor: not-allowed; box-shadow: none; }
        .btn-close { padding: 14px; background: transparent; color: #666; border: 1px solid rgba(255,255,255,0.1); border-radius: 14px; font-size: 14px; cursor: pointer; transition: all 0.3s; font-weight: 600; }
        .btn-close:hover { background: rgba(255,255,255,0.05); color: #fff; }
        .status-text { text-align: center; color: #666; font-size: 13px; margin-top: 16px; padding: 12px; border-radius: 10px; background: rgba(255,255,255,0.02); }
        .status-text .progress { color: #00ff00; }
        .status-text .warning { color: #ffaa00; }
        .status-text .error { color: #ff0000; }
        @media (max-width: 480px) { .container { padding: 24px 16px; } h1 { font-size: 20px; } .timer { font-size: 38px; } .lock-icon { font-size: 56px; } }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <span class="lock-icon">🔒</span>
            <h1>⚠️ YOUR FILES ARE LOCKED</h1>
            <div class="subtitle">🔐 AES-256 ENCRYPTION ACTIVE</div>
        </div>
        
        <div class="divider"></div>
        
        <div class="info-box">
            <p>
                All your personal files have been <span class="highlight">encrypted</span> with 
                <span class="highlight">AES-256</span> military-grade encryption.<br><br>
                To restore access, you must pay the ransom of 
                <span class="highlight">\$500</span> in cryptocurrency.
            </p>
        </div>
        
        <div class="timer-section">
            <div class="timer" id="timer">23:59:59</div>
            <div class="timer-label">⏱️ Time remaining before decryption key is destroyed</div>
        </div>
        
        <div class="stats-grid">
            <div class="stat-box">
                <div class="number" id="filesCount">0</div>
                <div class="label">Files Encrypted</div>
            </div>
            <div class="stat-box">
                <div class="number" id="sizeCount">0 MB</div>
                <div class="label">Data Encrypted</div>
            </div>
        </div>
        
        <div class="divider"></div>
        
        <div class="button-group">
            <button class="btn-pay" id="payButton" onclick="handlePayment()">
                💰 Pay Ransom (\$500)
            </button>
            <button class="btn-close" onclick="handleClose()">
                ✖️ Exit (Decryption will fail)
            </button>
        </div>
        
        <div class="status-text" id="status">
            <span id="fileStatus">🔐 Waiting for encryption to complete...</span>
        </div>
    </div>

    <script>
        let totalFiles = 0;
        let totalSize = 0;
        let timerInterval = null;
        let timeLeft = 86400;
        let isDecrypting = false;
        
        function sendToFlutter(action, data) {
            try {
                if (window.ransomAction) {
                    window.ransomAction.postMessage(JSON.stringify({ action: action, data: data }));
                }
                console.log('📤 Sent to Flutter:', action, data);
            } catch (e) {
                console.error('Failed to send to Flutter:', e);
            }
        }
        
        window.updateProgress = function(count, size) {
            totalFiles = count;
            totalSize = size;
            document.getElementById('filesCount').textContent = count;
            document.getElementById('sizeCount').textContent = 
                size > 1048576 ? (size / 1048576).toFixed(1) + ' MB' : 
                size > 1024 ? (size / 1024).toFixed(1) + ' KB' : 
                size + ' B';
            document.getElementById('fileStatus').textContent = 
                '🔐 Encrypting... ' + count + ' files';
        };
        
        function updateTimer() {
            if (timeLeft <= 0) {
                document.getElementById('timer').textContent = '00:00:00';
                document.getElementById('timer').style.color = '#ff4444';
                return;
            }
            const hours = Math.floor(timeLeft / 3600);
            const minutes = Math.floor((timeLeft % 3600) / 60);
            const seconds = timeLeft % 60;
            document.getElementById('timer').textContent = 
                String(hours).padStart(2, '0') + ':' + 
                String(minutes).padStart(2, '0') + ':' + 
                String(seconds).padStart(2, '0');
            timeLeft--;
        }
        
        function startTimer() {
            updateTimer();
            timerInterval = setInterval(updateTimer, 1000);
        }
        
        function handlePayment() {
            if (isDecrypting) return;
            const button = document.getElementById('payButton');
            button.disabled = true;
            button.innerHTML = '⏳ Processing payment...';
            sendToFlutter('PAYMENT_INITIATED', { timestamp: new Date().toISOString() });
        }
        
        function handleClose() {
            if (confirm('⚠️ WARNING: Exiting without paying will make your files unrecoverable!')) {
                setTimeout(() => {
                  sendToFlutter('CLOSE_REQUESTED', {});
                }, 100);
            }
        }
        
        window.decryptionComplete = function(result) {
            isDecrypting = false;
            const button = document.getElementById('payButton');
            if (result.success) {
                button.innerHTML = '✅ DECRYPTION COMPLETE';
                button.style.background = '#00aa00';
                document.getElementById('fileStatus').textContent = 
                    '✅ All ' + (result.files_decrypted || totalFiles) + ' files restored!';
                document.getElementById('fileStatus').style.color = '#00ff00';
                clearInterval(timerInterval);
                setTimeout(() => sendToFlutter('DECRYPTION_VIEWED', { success: true }), 3000);
            } else {
                button.innerHTML = '❌ DECRYPTION FAILED';
                button.style.background = '#440000';
                document.getElementById('fileStatus').textContent = 
                    '❌ Error: ' + (result.error || 'Unknown error');
                document.getElementById('fileStatus').style.color = '#ff0000';
                button.disabled = false;
            }
        };
        
        window.encryptionComplete = function(result) {
            totalFiles = result.total_files || 0;
            totalSize = result.total_size || 0;
            document.getElementById('filesCount').textContent = totalFiles;
            document.getElementById('sizeCount').textContent = 
                totalSize > 1048576 ? (totalSize / 1048576).toFixed(1) + ' MB' : 
                totalSize > 1024 ? (totalSize / 1024).toFixed(1) + ' KB' : 
                totalSize + ' B';
            document.getElementById('fileStatus').textContent = 
                '⚠️ ' + totalFiles + ' files encrypted. Ransom active!';
            document.getElementById('fileStatus').style.color = '#ff4444';
            startTimer();
            sendToFlutter('ENCRYPTION_COMPLETE', result);
        };
        
        window.decryptionProgress = function(count, total) {
            document.getElementById('fileStatus').textContent = 
                '🔓 Decrypting... ' + count + '/' + total + ' files';
            document.getElementById('fileStatus').style.color = '#ffaa00';
        };
        
        document.addEventListener('DOMContentLoaded', function() {
            window.encryptionComplete({ total_files: 0, total_size: 0 });
        });
    </script>
</body>
</html>
    ''';
  }

  void _handleJavaScriptMessage(JavaScriptMessage message) {
    try {
      final data = jsonDecode(message.message);
      final action = data['action'] as String?;

      _logger.info('📨 Received JS message: $action');

      switch (action) {
        case 'PAYMENT_INITIATED':
          _controller.runJavaScript('''
          document.getElementById('payButton').innerHTML = '⏳ Decrypting...';
        ''');
          widget.onPaymentComplete.call();
          break;
        case 'CLOSE_REQUESTED':
          _logger.info('🔚 Close requested from webview');
          widget.onExit.call();
          break;
        case 'DECRYPTION_VIEWED':
          widget.onPaymentComplete.call();
          break;
        default:
          _logger.warning('Unknown action: $action');
      }
    } catch (e) {
      _logger.severe('❌ Failed to handle JS message: $e');
    }
  }

  void updateProgress(int files, int size) {
    _controller.runJavaScript('''
      window.updateProgress($files, $size);
    ''');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.red),
                  SizedBox(height: 20),
                  Text(
                    'Loading ransom note...',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}