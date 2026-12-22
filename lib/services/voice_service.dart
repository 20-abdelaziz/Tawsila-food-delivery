import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/food_item.dart';
import '../models/restaurant.dart';

enum VoiceState { idle, listening, thinking }

/// Speech recognition + spoken replies for the voice assistant.
///
/// Arabic (Egyptian) is the default language; English is also supported.
class VoiceService extends ChangeNotifier {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttTried = false;
  bool _sttReady = false;
  bool _ttsReady = false;
  Set<String> _ttsLanguages = {};
  void Function(String text)? _onFinal;

  VoiceState state = VoiceState.idle;
  bool speaking = false;

  /// 'ar' or 'en'.
  String language = 'ar';

  /// Spoken replies on/off (text replies are always shown).
  bool speakReplies = true;
  String transcript = '';
  String? error;
  double soundLevel = 0;

  bool get speechAvailable => _sttReady;
  bool get isListening => state == VoiceState.listening;

  void setLanguage(String lang) {
    if (lang == language) return;
    language = lang;
    notifyListeners();
  }

  void toggleSpeakReplies() {
    speakReplies = !speakReplies;
    if (!speakReplies) stopSpeaking();
    notifyListeners();
  }

  /// True if the device has a voice for [lang] (unknown = assume yes).
  bool hasVoiceFor(String lang) => _ttsLanguages.isEmpty || _ttsLanguages.any((l) => l.toLowerCase().startsWith(lang));

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() {
        speaking = true;
        notifyListeners();
      });
      void done() {
        speaking = false;
        notifyListeners();
      }

      _tts.setCompletionHandler(done);
      _tts.setCancelHandler(done);
      _tts.setErrorHandler((_) => done());
      final langs = await _tts.getLanguages;
      if (langs is List) _ttsLanguages = langs.map((e) => e.toString()).toSet();
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
  }

  Future<bool> _initSpeech() async {
    if (_sttTried) return _sttReady;
    _sttTried = true;
    try {
      _sttReady = await _stt.initialize(onError: _onError, onStatus: _onStatus);
    } catch (e) {
      debugPrint('Speech init failed: $e');
      _sttReady = false;
    }
    return _sttReady;
  }

  /// Prepares both engines (call when the assistant opens).
  Future<void> prepare() async {
    await _initTts();
    await _initSpeech();
    notifyListeners();
  }

  void _onError(SpeechRecognitionError e) {
    debugPrint('Speech error: ${e.errorMsg}');
    if (state == VoiceState.listening) {
      state = VoiceState.idle;
      error = switch (e.errorMsg) {
        'error_no_match' || 'error_speech_timeout' || 'no-speech' =>
          language == 'ar' ? 'ماسمعتش حاجة، جرّب تاني.' : "I didn't hear anything. Please try again.",
        'not-allowed' || 'error_permission' || 'service-not-allowed' => language == 'ar'
            ? 'محتاج إذن استخدام الميكروفون. اسمح بيه من إعدادات المتصفح أو الموبايل.'
            : 'Microphone permission is needed. Allow it in your browser or phone settings.',
        'network' || 'error_network' => language == 'ar'
            ? 'التعرّف على الصوت محتاج إنترنت.'
            : 'Voice recognition needs an internet connection.',
        _ => language == 'ar' ? 'حصلت مشكلة في الميكروفون، جرّب تاني.' : 'Something went wrong with the microphone. Please try again.',
      };
      notifyListeners();
    }
  }

  void _onStatus(String status) {
    // Listening ended without a final phrase (silence or timeout).
    if ((status == 'done' || status == 'notListening') && state == VoiceState.listening) {
      Future.delayed(const Duration(milliseconds: 400), () {
        if (state != VoiceState.listening) return;
        if (transcript.trim().isNotEmpty) {
          _finish(transcript);
        } else {
          state = VoiceState.idle;
          notifyListeners();
        }
      });
    }
  }

  void _finish(String text) {
    if (state != VoiceState.listening) return;
    state = VoiceState.thinking;
    notifyListeners();
    final cb = _onFinal;
    _onFinal = null;
    cb?.call(text);
  }

  /// Starts listening; [onFinal] gets the recognised phrase.
  Future<void> listen(void Function(String text) onFinal) async {
    await stopSpeaking();
    error = null;
    if (!await _initSpeech()) {
      error = language == 'ar'
          ? 'التعرّف على الصوت مش متاح على الجهاز أو المتصفح ده. تقدر تكتب طلبك تحت.'
          : 'Voice recognition is not available on this device or browser. You can type your request below.';
      notifyListeners();
      return;
    }
    transcript = '';
    soundLevel = 0;
    _onFinal = onFinal;
    state = VoiceState.listening;
    notifyListeners();
    try {
      await _stt.listen(
        onResult: (r) {
          transcript = r.recognizedWords;
          notifyListeners();
          if (r.finalResult && transcript.trim().isNotEmpty) _finish(transcript);
        },
        onSoundLevelChange: (level) {
          soundLevel = level;
          notifyListeners();
        },
        listenOptions: SpeechListenOptions(
          localeId: language == 'ar' ? 'ar-EG' : 'en-US',
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.search,
        ),
      );
    } catch (e) {
      debugPrint('listen failed: $e');
      state = VoiceState.idle;
      error = language == 'ar' ? 'مقدرتش أشغّل الميكروفون.' : 'Could not start the microphone.';
      notifyListeners();
    }
  }

  Future<void> stopListening() async {
    if (state == VoiceState.listening) {
      await _stt.stop();
      if (transcript.trim().isEmpty) {
        state = VoiceState.idle;
        notifyListeners();
      }
    }
  }

  void clearError() {
    if (error == null) return;
    error = null;
    notifyListeners();
  }

  /// Call after a command has been handled.
  void done() {
    state = VoiceState.idle;
    notifyListeners();
  }

  /// Reads [text] aloud (in [lang], default: the assistant's language).
  Future<void> speak(String text, {String? lang, bool force = false}) async {
    if ((!speakReplies && !force) || text.trim().isEmpty) return;
    await _initTts();
    final l = lang ?? language;
    try {
      await _tts.stop();
      final locale = l == 'ar' ? 'ar-EG' : 'en-US';
      final ok = await _tts.isLanguageAvailable(locale);
      await _tts.setLanguage(ok == true || ok == 1 ? locale : (l == 'ar' ? 'ar' : 'en'));
      // A little slower than normal so everyone can follow.
      await _tts.setSpeechRate(kIsWeb ? 0.9 : 0.43);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      speaking = true;
      notifyListeners();
      unawaited(_tts.speak(text).whenComplete(() {
        speaking = false;
        notifyListeners();
      }));
    } catch (e) {
      speaking = false;
      debugPrint('TTS failed: $e');
      notifyListeners();
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    if (speaking) {
      speaking = false;
      notifyListeners();
    }
  }
}

/// What the screen in front of the customer is showing, so voice commands
/// like "read this" or "add it to my cart" know what "this" is.
class VoiceContext {
  VoiceContext._();
  static FoodItem? item;
  static Restaurant? restaurant;

  static void showItem(FoodItem i) => item = i;
  static void hideItem(FoodItem i) {
    if (item?.id == i.id) item = null;
  }

  static void showRestaurant(Restaurant r) => restaurant = r;
  static void hideRestaurant(Restaurant r) {
    if (restaurant?.id == r.id) restaurant = null;
  }
}
