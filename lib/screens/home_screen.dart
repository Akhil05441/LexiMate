import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../services/gemini_service.dart';

enum TtsState { playing, stopped, paused, continued }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final GeminiService _geminiService = GeminiService();
  final FlutterTts _flutterTts = FlutterTts();
  final ImagePicker _picker = ImagePicker();

  // Chat Data
  final List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController(); // Auto-scroll

  // Audio State
  TtsState _ttsState = TtsState.stopped;
  String _currentTextBeingSpoken = ""; 

  // Language Data
  String _selectedLanguage = 'English';
  final Map<String, String> _languages = {
    'English': 'en-US',
    'Hindi': 'hi-IN',
    'Spanish': 'es-ES',
    'French': 'fr-FR',
    'German': 'de-DE',
  };

  @override
  void initState() {
    super.initState();
    _setupVoice();
    Future.delayed(const Duration(seconds: 1), () => _showWelcomeDialog());
  }

  void _setupVoice() async {
    await _flutterTts.awaitSpeakCompletion(true);
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5); 

    _flutterTts.setStartHandler(() {
      setState(() => _ttsState = TtsState.playing);
    });

    _flutterTts.setCompletionHandler(() {
      setState(() => _ttsState = TtsState.stopped);
    });

    _flutterTts.setPauseHandler(() {
      setState(() => _ttsState = TtsState.paused);
    });

    _flutterTts.setContinueHandler(() {
      setState(() => _ttsState = TtsState.continued);
    });

    _flutterTts.setErrorHandler((msg) {
      setState(() => _ttsState = TtsState.stopped);
    });
  }

  void _showWelcomeDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        title: const Row(
          children: [
            Text("🦉 ", style: TextStyle(fontSize: 30)),
            Text("Hi, I'm Lexi!", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueAccent)),
          ],
        ),
        content: const Text(
          "I'm here to help you read.\n\n▶️ Play: I'll read to you.\n⏸️ Pause: Take a break.\n📸 Camera: I can read photos too!",
          style: TextStyle(fontSize: 16, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blueAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            onPressed: () => Navigator.pop(context), 
            child: const Text("Let's Go!", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  // --- LOGIC FUNCTIONS ---

  Future<void> _pauseSpeaking() async {
    await _flutterTts.pause();
    setState(() => _ttsState = TtsState.paused);
  }

  Future<void> _resumeSpeaking() async {
    if (_currentTextBeingSpoken.isEmpty) return;
    String cleanText = _currentTextBeingSpoken.replaceAll(RegExp(r'[*#_]'), '');
    await _flutterTts.speak(cleanText);
  }

  Future<void> _speakNewMessage(String text) async {
    await _flutterTts.stop(); 
    setState(() {
      _currentTextBeingSpoken = text;
    });
    String cleanText = text.replaceAll(RegExp(r'[*#_]'), '');
    await _flutterTts.speak(cleanText);
  }

  void _startNewChat() async {
    await _flutterTts.stop(); 
    setState(() {
      _messages.clear(); 
      _textController.clear();
      _ttsState = TtsState.stopped;
      _currentTextBeingSpoken = "";
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("✨ Chat cleared! Ready for a new topic.")),
    );
  }

  void _addMessage(String sender, String text) {
    setState(() {
      _messages.add({"sender": sender, "text": text});
    });
    // Auto-scroll to bottom
    Future.delayed(const Duration(milliseconds: 100), () {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage() async {
    if (_textController.text.isEmpty) return;
    final text = _textController.text;
    _textController.clear();
    setState(() => _isLoading = true);
    _addMessage("User", text);

    try {
      final response = await _geminiService.simplifyText(text, _selectedLanguage);
      _addMessage("AI", response);
      _speakNewMessage(response); 
    } catch (e) {
      _addMessage("System", "Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image == null) return;
      setState(() => _isLoading = true);
      _addMessage("User", "📸 [Scanning Image...]");
      final imageBytes = await image.readAsBytes();
      final response = await _geminiService.analyzeImage(imageBytes, _selectedLanguage);
      _addMessage("AI", response);
      _speakNewMessage(response);
    } catch (e) {
      _addMessage("System", "Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _changeLanguage(String langName) async {
    setState(() => _selectedLanguage = langName);
    await _flutterTts.setLanguage(_languages[langName]!);
    Navigator.pop(context);
  }

  // --- UI BUILDING BLOCKS ---

  @override
  Widget build(BuildContext context) {
    bool canResume = (_ttsState != TtsState.playing && _currentTextBeingSpoken.isNotEmpty);
    bool canPause = (_ttsState == TtsState.playing);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Modern Grey-White Background
      body: SafeArea(
        child: Column(
          children: [
            // 1. THE "CONTROL DECK" (Header)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("LexiMate 🦉", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
                  
                  // Control Buttons Row
                  Row(
                    children: [
                      // Play/Resume
                      _buildHeaderBtn(
                        icon: Icons.play_arrow_rounded,
                        color: Colors.green,
                        isActive: canResume,
                        onTap: canResume ? _resumeSpeaking : null,
                      ),
                      const SizedBox(width: 10),
                      // Pause
                      _buildHeaderBtn(
                        icon: Icons.pause_rounded,
                        color: Colors.amber,
                        isActive: canPause,
                        onTap: canPause ? _pauseSpeaking : null,
                      ),
                      const SizedBox(width: 10),
                      // Refresh
                      _buildHeaderBtn(
                        icon: Icons.refresh_rounded,
                        color: Colors.blueGrey,
                        isActive: true,
                        onTap: _startNewChat,
                      ),
                      const SizedBox(width: 10),
                      // Settings
                      _buildHeaderBtn(
                        icon: Icons.settings_rounded,
                        color: Colors.grey,
                        isActive: true,
                        onTap: () => _showSettingsSheet(),
                      ),
                    ],
                  )
                ],
              ),
            ),

            // 2. CHAT AREA
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(20),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isUser = msg['sender'] == "User";
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Row(
                      mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isUser) const CircleAvatar(backgroundColor: Colors.white, child: Text("🦉", style: TextStyle(fontSize: 20))), // AI Avatar
                        const SizedBox(width: 10),
                        
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              gradient: isUser 
                                ? const LinearGradient(colors: [Color(0xFF6A11CB), Color(0xFF2575FC)]) // User Gradient
                                : const LinearGradient(colors: [Colors.white, Colors.white]), // AI White
                              color: isUser ? null : Colors.white,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(20),
                                topRight: const Radius.circular(20),
                                bottomLeft: isUser ? const Radius.circular(20) : Radius.zero,
                                bottomRight: isUser ? Radius.zero : const Radius.circular(20),
                              ),
                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(2, 2))],
                              border: isUser ? null : Border.all(color: Colors.grey.shade200),
                            ),
                            child: DefaultTextStyle(
                              style: TextStyle(
                                color: isUser ? Colors.white : Colors.black87,
                                fontSize: 16,
                                height: 1.4,
                              ),
                              child: MarkdownBody(
                                data: msg['text']!,
                                styleSheet: MarkdownStyleSheet(
                                  p: TextStyle(color: isUser ? Colors.white : Colors.black87),
                                  strong: TextStyle(fontWeight: FontWeight.bold, color: isUser ? Colors.white : Colors.blueAccent),
                                ),
                              ),
                            ),
                          ),
                        ),
                        
                        const SizedBox(width: 10),
                        if (isUser) const CircleAvatar(backgroundColor: Color(0xFF2575FC), child: Icon(Icons.person, color: Colors.white)), // User Avatar
                      ],
                    ),
                  );
                },
              ),
            ),

            if (_isLoading) 
              const Padding(
                padding: EdgeInsets.all(8.0),
                child: Text("Thinking... 🦉", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
              ),

            // 3. INPUT CAPSULE
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -5))],
              ),
              child: Row(
                children: [
                  // Camera & Gallery Buttons
                  _buildInputBtn(Icons.camera_alt_rounded, Colors.purpleAccent, () => _pickImage(ImageSource.camera)),
                  const SizedBox(width: 10),
                  _buildInputBtn(Icons.photo_library_rounded, Colors.orangeAccent, () => _pickImage(ImageSource.gallery)),
                  
                  const SizedBox(width: 10),
                  
                  // Text Field
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: TextField(
                        controller: _textController,
                        decoration: InputDecoration(
                          hintText: "Ask in $_selectedLanguage...",
                          hintStyle: TextStyle(color: Colors.grey.shade500),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(width: 10),
                  
                  // Send Button
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [Color(0xFF2575FC), Color(0xFF6A11CB)]),
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- WIDGET HELPERS ---

  Widget _buildHeaderBtn({required IconData icon, required Color color, required bool isActive, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.1) : Colors.grey.shade100,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: isActive ? color : Colors.grey.shade400, size: 26),
      ),
    );
  }

  Widget _buildInputBtn(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }

  void _showSettingsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Choose Language 🗣️", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ..._languages.keys.map((lang) => ListTile(
              title: Text(lang, style: const TextStyle(fontSize: 18)),
              leading: Radio(
                value: lang,
                groupValue: _selectedLanguage,
                activeColor: Colors.blueAccent,
                onChanged: (val) => _changeLanguage(val!),
              ),
              onTap: () => _changeLanguage(lang),
            )),
          ],
        ),
      ),
    );
  }
}