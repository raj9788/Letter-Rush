// import 'dart:async';
// import 'dart:math';
// import 'package:flame/components.dart';
// import 'package:flame/events.dart';
// import 'package:flame/game.dart';
// import 'package:flame/effects.dart';
// import 'package:flame_forge2d/flame_forge2d.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';

// void main() {
//   runApp(
//     MaterialApp(
//       debugShowCheckedModeBanner: false,
//       home: Scaffold(
//         backgroundColor: Colors.black87,
//         body: SafeArea(
//           child: LayoutBuilder(
//             builder: (context, constraints) {
//               return Container(
//                 width: constraints.maxWidth,
//                 height: constraints.maxHeight,
//                 alignment: Alignment.center,
//                 child: AspectRatio(
//                   aspectRatio: 9 / 16,
//                   child: Container(
//                     margin: const EdgeInsets.all(20),
//                     decoration: BoxDecoration(
//                       color: Colors.grey[900],
//                       borderRadius: BorderRadius.circular(20),
//                     ),
//                     clipBehavior: Clip.antiAlias,
//                     child: GameWidget(game: PinballLetterGame()),
//                   ),
//                 ),
//               );
//             },
//           ),
//         ),
//       ),
//     ),
//   );
// }

// // --- Game Configuration ---
// class GameConfig {
//   static const int initialLives = 3;
//   static const double initialFallingImpulse = 0.5; // Impulse for dynamic bodies
//   static const double maxFallingImpulse = 3.0;
//   static const double impulseIncreaseRate =
//       0.2; // Impulse per increase interval

//   static const double initialPaddleWidth = 120.0; // pixels
//   static const double minPaddleWidth = 80.0; // pixels
//   static const double paddleShrinkRate = 5.0; // pixels per shrink interval

//   static const double initialSpawnInterval = 2.0; // seconds
//   static const double minSpawnInterval = 0.8; // seconds
//   static const double spawnIntervalDecreaseRate = 0.2; // seconds per decrease
//   static const double difficultyIncreaseInterval = 10.0; // seconds

//   static const double paddleYPosition = 0.90; // % of screen height from top
//   static const double groundYPosition = 0.95; // % of screen height from top

//   static const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

//   // Letter Spacing configuration
//   static const double letterSpawnMargin = 10.0; // Padding between letters
//   static const double letterOverlapThreshold =
//       5.0; // Max allowed overlap before considering blocked
// }

// // --- Main Game Class ---
// class PinballLetterGame extends Forge2DGame<Forge2DWorld>
//     with
//         HasKeyboardHandlerComponents,
//         HasCollisionDetection,
//         DragCallbacks,
//         TapCallbacks {
//   final Random _random = Random();

//   // Game state variables
//   String _targetLetter = 'A';
//   int _score = 0;
//   int _lives = GameConfig.initialLives;
//   double _currentFallingImpulse = GameConfig.initialFallingImpulse;
//   double _currentPaddleWidth = GameConfig.initialPaddleWidth;
//   bool _gameOver = false;
//   bool _isGameStarted = false;

//   // UI components
//   late TextComponent targetLetterDisplay;
//   late TextComponent scoreDisplay;
//   late TextComponent livesDisplay;
//   late TextComponent gameOverDisplay;
//   late TextComponent startScreenTargetLetter; // For the initial big letter

//   // Game components
//   late PaddleComponent _paddle;
//   late LetterSpawner _letterSpawner;
//   late TimerComponent _difficultyTimer;
//   double _currentSpawnInterval = GameConfig.initialSpawnInterval;

//   PinballLetterGame()
//     : super(
//         zoom: 1.0,
//         gravity: Vector2(0, 9.8), // Standard gravity for realistic falling
//       );

//   @override
//   Future<void> onLoad() async {
//     await super.onLoad();

//     // Align the camera to the top-left.
//     // This makes the world coordinates match the screen coordinates.
//     camera.viewfinder.anchor = Anchor.topLeft;

//     // Initial game state setup
//     _score = 0;
//     _lives = GameConfig.initialLives;
//     _currentFallingImpulse = GameConfig.initialFallingImpulse;
//     _currentPaddleWidth = GameConfig.initialPaddleWidth;
//     _gameOver = false;
//     _isGameStarted = false;
//     _currentSpawnInterval = GameConfig.initialSpawnInterval;

//     // --- Add UI Components (HUD) ---
//     targetLetterDisplay = TextComponent(
//       text: 'Target: $_targetLetter',
//       position: Vector2(10, 10),
//       textRenderer: TextPaint(
//         style: const TextStyle(fontSize: 24, color: Colors.blue),
//       ),
//     );
//     scoreDisplay = TextComponent(
//       text: 'Score: $_score',
//       position: Vector2(size.x / 2, 10),
//       anchor: Anchor.topCenter,
//       textRenderer: TextPaint(
//         style: const TextStyle(fontSize: 24, color: Colors.blue),
//       ),
//     );
//     livesDisplay = TextComponent(
//       text: 'Lives: $_lives',
//       position: Vector2(size.x - 10, 10),
//       anchor: Anchor.topRight,
//       textRenderer: TextPaint(
//         style: const TextStyle(fontSize: 24, color: Colors.red),
//       ),
//     );
//     gameOverDisplay = TextComponent(
//       text: 'GAME OVER!\nTap to Restart',
//       position: Vector2(size.x / 2, size.y / 2),
//       anchor: Anchor.center,
//       textRenderer: TextPaint(
//         style: const TextStyle(
//           fontSize: 36,
//           color: Colors.transparent, // Hidden initially
//           fontWeight: FontWeight.bold,
//         ),
//       ),
//       priority: 10, // Ensure it's on top
//     );

//     // The large letter shown at the start of the game
//     startScreenTargetLetter = TextComponent(
//       text: _targetLetter,
//       position: Vector2(size.x / 2, size.y / 2),
//       anchor: Anchor.center,
//       scale: Vector2.all(4.0),
//       textRenderer: TextPaint(
//         style: const TextStyle(
//           fontSize: 32,
//           color: Colors.white,
//           fontWeight: FontWeight.bold,
//         ),
//       ),
//       priority: 20,
//     );

//     // Add UI components to the camera's viewport so they are not affected by camera movement.
//     camera.viewport.add(targetLetterDisplay);
//     camera.viewport.add(scoreDisplay);
//     camera.viewport.add(livesDisplay);
//     camera.viewport.add(gameOverDisplay);
//     camera.viewport.add(startScreenTargetLetter);

//     // Set the first target letter
//     _updateTargetLetter(isFirstTime: true);

//     // --- Add Game Components to the world ---
//     _paddle = PaddleComponent(
//       initialWidth: _currentPaddleWidth,
//       yPos: size.y * GameConfig.paddleYPosition,
//     );
//     world.add(_paddle);

//     world.add(Ground(yPos: size.y * GameConfig.groundYPosition));

//     _letterSpawner = LetterSpawner(
//       spawnInterval: _currentSpawnInterval,
//       gameRef: this,
//       gameWidth: size.x,
//       letterSize: LetterComponent.defaultSize,
//     );
//     world.add(_letterSpawner);

//     _difficultyTimer = TimerComponent(
//       period: GameConfig.difficultyIncreaseInterval,
//       repeat: true,
//       onTick: _increaseDifficulty,
//       autoStart: false,
//     );
//     world.add(_difficultyTimer);

//     // Animate the first target letter, then start the game
//     _animateNewTargetLetter();
//   }

//   void _animateNewTargetLetter({bool isRestart = false}) {
//     startScreenTargetLetter.text = _targetLetter;
//     startScreenTargetLetter.scale = Vector2.all(4.0);
//     startScreenTargetLetter.position = Vector2(size.x / 2, size.y / 2);

//     if (isRestart &&
//         !camera.viewport.children.contains(startScreenTargetLetter)) {
//       camera.viewport.add(startScreenTargetLetter);
//     }

//     startScreenTargetLetter.add(
//       SequenceEffect(
//         [
//           ScaleEffect.to(
//             Vector2.all(1.0),
//             EffectController(duration: 0.5, curve: Curves.easeOut),
//           ),
//           MoveEffect.to(
//             targetLetterDisplay.position +
//                 Vector2(
//                   targetLetterDisplay.size.x / 2,
//                   targetLetterDisplay.size.y / 2,
//                 ),
//             EffectController(duration: 0.8, curve: Curves.easeInQuad),
//           ),
//           RemoveEffect(),
//         ],
//         onComplete: () {
//           if (!_isGameStarted) {
//             _isGameStarted = true;
//             _letterSpawner.start();
//             _difficultyTimer.timer.start();
//           }
//         },
//       ),
//     );
//   }

//   @override
//   void update(double dt) {
//     super.update(dt);
//     if (_gameOver) {
//       return;
//     }
//     scoreDisplay.text = 'Score: $_score';
//     livesDisplay.text = 'Lives: $_lives';
//   }

//   @override
//   void onTapUp(TapUpEvent event) {
//     if (_gameOver) {
//       _restartGame();
//     }
//   }

//   String _generateRandomLetter() {
//     String newLetter;
//     do {
//       newLetter =
//           GameConfig.alphabet[_random.nextInt(GameConfig.alphabet.length)];
//     } while (newLetter == _targetLetter); // Ensure new letter is different
//     return newLetter;
//   }

//   // Generates a new target letter and updates the UI
//   void _updateTargetLetter({bool isFirstTime = false}) {
//     _targetLetter = isFirstTime ? 'A' : _generateRandomLetter();
//     targetLetterDisplay.text = 'Target: $_targetLetter';
//   }

//   String generateLetterContent(bool isTarget) {
//     if (isTarget) {
//       return _targetLetter;
//     } else {
//       return _generateRandomLetter();
//     }
//   }

//   void _increaseDifficulty() {
//     if (_gameOver) return;

//     _currentFallingImpulse = min(
//       GameConfig.maxFallingImpulse,
//       _currentFallingImpulse + GameConfig.impulseIncreaseRate,
//     );

//     _currentPaddleWidth = max(
//       GameConfig.minPaddleWidth,
//       _currentPaddleWidth - GameConfig.paddleShrinkRate,
//     );
//     _paddle.updateWidth(_currentPaddleWidth);

//     _currentSpawnInterval = max(
//       GameConfig.minSpawnInterval,
//       _currentSpawnInterval - GameConfig.spawnIntervalDecreaseRate,
//     );

//     _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
//   }

//   void incrementScore(int amount) {
//     _score += amount;
//     // Get a new target letter on successful catch
//     _updateTargetLetter();
//   }

//   void loseLife() {
//     if (_gameOver) return; // Prevent losing lives after game over

//     _lives--;

//     // --- VISUAL FEEDBACK FOR LOSING A LIFE ---
//     // 1. Shake the camera
//     camera.viewfinder.add(
//       MoveByEffect(
//         Vector2(5, 0),
//         EffectController(duration: 0.05, alternate: true, repeatCount: 4),
//       ),
//     );

//     // 2. Shake the lives display
//     livesDisplay.add(
//       SequenceEffect([
//         MoveEffect.by(Vector2(-2, 0), EffectController(duration: 0.05)),
//         MoveEffect.by(Vector2(4, 0), EffectController(duration: 0.05)),
//         MoveEffect.by(Vector2(-2, 0), EffectController(duration: 0.05)),
//       ]),
//     );

//     if (_lives <= 0) {
//       _endGame();
//     }
//   }

//   void _endGame() {
//     _gameOver = true;
//     _letterSpawner.pause();
//     _difficultyTimer.timer.pause();

//     gameOverDisplay.textRenderer = TextPaint(
//       style: const TextStyle(
//         fontSize: 36,
//         color: Colors.red,
//         fontWeight: FontWeight.bold,
//       ),
//     );

//     // Use world.children because letters are in the world
//     world.children.whereType<LetterComponent>().forEach((letter) {
//       letter.add(RemoveEffect());
//     });
//   }

//   void _restartGame() {
//     // Reset game state
//     _gameOver = false;
//     _score = 0;
//     _lives = GameConfig.initialLives;
//     _currentFallingImpulse = GameConfig.initialFallingImpulse;
//     _currentPaddleWidth = GameConfig.initialPaddleWidth;
//     _currentSpawnInterval = GameConfig.initialSpawnInterval;

//     // Reset UI
//     _updateTargetLetter(
//       isFirstTime: true,
//     ); // Reset to 'A' or a new random letter
//     gameOverDisplay.textRenderer = TextPaint(
//       style: const TextStyle(fontSize: 36, color: Colors.transparent),
//     );

//     // Reset paddle
//     _paddle.updateWidth(GameConfig.initialPaddleWidth);
//     _paddle.body.setTransform(
//       Vector2(size.x / 2, size.y * GameConfig.paddleYPosition),
//       0,
//     );

//     // Reset spawner and difficulty
//     _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
//     _letterSpawner.start();
//     _difficultyTimer.timer.start();

//     // Show the new target animation
//     _animateNewTargetLetter(isRestart: true);
//   }
// }

// // --- Letter Spawner Component ---
// class LetterSpawner extends Component {
//   final PinballLetterGame gameRef;
//   final double gameWidth;
//   final double letterSize;
//   late TimerComponent _timer;

//   final List<double> _occupiedSlots = [];

//   LetterSpawner({
//     required double spawnInterval,
//     required this.gameRef,
//     required this.gameWidth,
//     required this.letterSize,
//   }) {
//     _timer = TimerComponent(
//       period: spawnInterval,
//       repeat: true,
//       onTick: _attemptSpawn,
//       autoStart: false,
//     );
//   }

//   @override
//   Future<void> onLoad() async {
//     await super.onLoad();
//     add(_timer);
//   }

//   void updateSpawnInterval(double newInterval) {
//     _timer.timer.limit = newInterval;
//   }

//   void start() => _timer.timer.start();
//   void pause() => _timer.timer.pause();

//   void _attemptSpawn() {
//     if (gameRef._gameOver || !gameRef._isGameStarted) return;

//     final double spawnAreaLeft =
//         LetterComponent.defaultSize / 2 + GameConfig.letterSpawnMargin;
//     final double spawnAreaRight =
//         gameWidth -
//         (LetterComponent.defaultSize / 2 + GameConfig.letterSpawnMargin);
//     final double effectiveSpawnWidth = spawnAreaRight - spawnAreaLeft;

//     final int maxSlots =
//         (effectiveSpawnWidth / (letterSize + GameConfig.letterSpawnMargin))
//             .floor();
//     if (maxSlots <= 0) return;

//     List<double> possibleXPositions = [];
//     for (int i = 0; i < maxSlots; i++) {
//       possibleXPositions.add(
//         spawnAreaLeft + i * (letterSize + GameConfig.letterSpawnMargin),
//       );
//     }

//     possibleXPositions.shuffle(gameRef._random);

//     double? spawnX;
//     for (final x in possibleXPositions) {
//       bool isOccupied = false;
//       for (final occupiedX in _occupiedSlots) {
//         if ((x - occupiedX).abs() <
//             letterSize + GameConfig.letterOverlapThreshold) {
//           isOccupied = true;
//           break;
//         }
//       }
//       if (!isOccupied) {
//         spawnX = x;
//         break;
//       }
//     }

//     if (spawnX != null) {
//       final bool isTarget = gameRef._random.nextDouble() < 0.35;
//       final String content = gameRef.generateLetterContent(isTarget);
//       final LetterComponent newLetter = LetterComponent(
//         content: content,
//         isTarget: isTarget,
//         initialImpulseY: gameRef._currentFallingImpulse,
//       );
//       newLetter.startPosition = Vector2(spawnX, 0);
//       gameRef.world.add(newLetter);

//       _occupiedSlots.add(spawnX);
//       newLetter.add(
//         TimerComponent(
//           period: 0.5,
//           onTick: () => _occupiedSlots.remove(spawnX),
//           removeOnFinish: true,
//         ),
//       );
//     }
//   }
// }

// // --- Paddle Component ---
// class PaddleComponent extends BodyComponent<PinballLetterGame>
//     with KeyboardHandler, DragCallbacks {
//   final double initialWidth;
//   final double yPos;
//   double currentWidth;
//   final double height = 10.0;
//   final double speed = 300.0;

//   final Vector2 _movementDirection = Vector2.zero();

//   PaddleComponent({required this.initialWidth, required this.yPos})
//     : currentWidth = initialWidth,
//       super(priority: 5);

//   @override
//   Body createBody() {
//     final worldHalfWidth = (currentWidth / 2) / game.camera.viewfinder.zoom;
//     final worldHalfHeight = (height / 2) / game.camera.viewfinder.zoom;

//     final shape = PolygonShape();
//     shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);

//     final fixtureDef = FixtureDef(shape, isSensor: true);

//     final bodyDef = BodyDef(
//       type: BodyType.kinematic,
//       position: Vector2(game.size.x / 2, yPos),
//     );

//     return world.createBody(bodyDef)..createFixture(fixtureDef);
//   }

//   void updateWidth(double newWidth) {
//     body.destroyFixture(body.fixtures.first);
//     currentWidth = newWidth;
//     final worldHalfWidth = (currentWidth / 2) / game.camera.viewfinder.zoom;
//     final worldHalfHeight = (height / 2) / game.camera.viewfinder.zoom;

//     final shape = PolygonShape();
//     shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);
//     final fixtureDef = FixtureDef(shape, isSensor: true);
//     body.createFixture(fixtureDef);
//   }

//   @override
//   void update(double dt) {
//     super.update(dt);
//     body.linearVelocity.x = _movementDirection.x * speed;

//     final halfWidth = currentWidth / 2;
//     if (body.position.x - halfWidth < 0) {
//       body.setTransform(Vector2(halfWidth, body.position.y), 0);
//       body.linearVelocity.x = 0;
//     } else if (body.position.x + halfWidth > game.size.x) {
//       body.setTransform(Vector2(game.size.x - halfWidth, body.position.y), 0);
//       body.linearVelocity.x = 0;
//     }
//   }

//   @override
//   bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
//     if (event is KeyDownEvent) {
//       if (keysPressed.contains(LogicalKeyboardKey.arrowLeft)) {
//         _movementDirection.x = -1;
//         return true;
//       } else if (keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
//         _movementDirection.x = 1;
//         return true;
//       }
//     } else if (event is KeyUpEvent) {
//       if (!keysPressed.contains(LogicalKeyboardKey.arrowLeft) &&
//           !keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
//         _movementDirection.x = 0;
//       }
//     }
//     return true;
//   }

//   @override
//   void render(Canvas canvas) {
//     final rect = Rect.fromCenter(
//       center: Offset.zero,
//       width: currentWidth,
//       height: height,
//     );
//     final paint = Paint()..color = Colors.blue.shade700;
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(rect, const Radius.circular(5)),
//       paint,
//     );
//   }

//   @override
//   bool onDragUpdate(DragUpdateEvent event) {
//     final newX = body.position.x + event.localDelta.x;
//     final halfWidth = currentWidth / 2;

//     if (newX - halfWidth >= 0 && newX + halfWidth <= game.size.x) {
//       body.setTransform(Vector2(newX, body.position.y), 0);
//     }
//     return false;
//   }
// }

// // --- Falling Letter Component ---
// class LetterComponent extends BodyComponent<PinballLetterGame>
//     with ContactCallbacks {
//   final String content;
//   final bool isTarget;
//   final double initialImpulseY;
//   static const double defaultSize = 40.0;
//   final double size = defaultSize;
//   late Vector2 startPosition;

//   LetterComponent({
//     required this.content,
//     required this.isTarget,
//     required this.initialImpulseY,
//   }) : super(priority: 0);

//   @override
//   Body createBody() {
//     final worldHalfSize = (size / 2) / game.camera.viewfinder.zoom;

//     final shape = PolygonShape();
//     shape.setAsBox(worldHalfSize, worldHalfSize, Vector2.zero(), 0);

//     final fixtureDef = FixtureDef(
//       shape,
//       density: 1.0,
//       friction: 0.0,
//       restitution: 0.1,
//     );

//     final bodyDef = BodyDef(type: BodyType.dynamic, position: Vector2.zero());

//     return world.createBody(bodyDef)..createFixture(fixtureDef);
//   }

//   @override
//   Future<void> onLoad() async {
//     await super.onLoad();
//     body.setTransform(startPosition, 0);
//     body.applyLinearImpulse(Vector2(0, initialImpulseY));
//   }

//   @override
//   void update(double dt) {
//     super.update(dt);
//     // Rule #3 and #4: Letter goes past the paddle
//     if (body.position.y > game.size.y * GameConfig.groundYPosition + size / 2) {
//       // Rule #3: Lose a life ONLY if a TARGET letter is missed
//       if (isTarget) {
//         game.loseLife();
//       }
//       // Rule #4: Non-target letters are removed with no penalty
//       add(RemoveEffect());
//     }
//   }

//   @override
//   void render(Canvas canvas) {
//     final paint = Paint()
//       ..color = isTarget ? Colors.green.shade400 : Colors.orange.shade200;
//     final rect = Rect.fromCenter(
//       center: Offset.zero,
//       width: size,
//       height: size,
//     );
//     canvas.drawRRect(
//       RRect.fromRectAndRadius(rect, const Radius.circular(5)),
//       paint,
//     );

//     final textPaint = TextPaint(
//       style: TextStyle(
//         fontSize: 28,
//         fontWeight: FontWeight.bold,
//         color: isTarget ? Colors.white : Colors.black87,
//       ),
//     );
//     final offset = textPaint.toTextPainter(content).size;
//     textPaint.render(
//       canvas,
//       content,
//       Vector2(-offset.width / 2, -offset.height / 2 + 2),
//     );
//   }

//   // ===================================================================
//   // IMPORTANT: THIS IS THE METHOD THAT HANDLES SCORING POINTS
//   // ===================================================================
//   @override
//   void beginContact(Object other, Contact contact) {
//     // This code runs when the letter touches another object.
//     // We check if the other object is the Paddle.
//     if (other is PaddleComponent) {
//       // Rule #1: If the letter is the correct target...
//       if (isTarget) {
//         // ...THEN WE ADD 10 POINTS TO THE SCORE.
//         game.incrementScore(10);

//         // Then, the letter vanishes with a success effect.
//         add(
//           SequenceEffect([
//             ScaleEffect.to(
//               Vector2.all(0.0),
//               EffectController(duration: 0.2, curve: Curves.easeIn),
//             ),
//             RemoveEffect(),
//           ]),
//         );
//       } else {
//         // Rule #2: If the letter is the wrong one, you lose a life.
//         game.loseLife();

//         // The wrong letter vanishes with a penalty effect.
//         add(
//           SequenceEffect([
//             OpacityEffect.to(0, EffectController(duration: 0.3)),
//             RemoveEffect(),
//           ]),
//         );
//       }
//     }
//   }
// }

// // --- Ground Component (invisible for collision detection) ---
// class Ground extends BodyComponent<PinballLetterGame> {
//   final double yPos;
//   Ground({required this.yPos});

//   @override
//   Body createBody() {
//     final worldGameWidth = game.size.x / game.camera.viewfinder.zoom;
//     final shape = EdgeShape()..set(Vector2(0, 0), Vector2(worldGameWidth, 0));
//     final fixtureDef = FixtureDef(shape, isSensor: true);
//     final bodyDef = BodyDef(type: BodyType.static, position: Vector2(0, yPos));
//     return world.createBody(bodyDef)..createFixture(fixtureDef);
//   }
// }
import 'dart:async';
import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/effects.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black87,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Container(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: GameWidget(game: PinballLetterGame()),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

// --- Game Configuration ---
class GameConfig {
  static const int initialLives = 3;
  static const double initialFallingImpulse = 0.5; // Impulse for dynamic bodies
  static const double maxFallingImpulse = 3.0;
  static const double impulseIncreaseRate =
      0.2; // Impulse per increase interval

  static const double initialPaddleWidth = 120.0; // pixels
  static const double minPaddleWidth = 80.0; // pixels
  static const double paddleShrinkRate = 5.0; // pixels per shrink interval

  static const double initialSpawnInterval = 2.0; // seconds
  static const double minSpawnInterval = 0.8; // seconds
  static const double spawnIntervalDecreaseRate = 0.2; // seconds per decrease
  static const double difficultyIncreaseInterval = 10.0; // seconds

  static const double paddleYPosition = 0.90; // % of screen height from top
  static const double groundYPosition = 0.95; // % of screen height from top

  static const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  // Letter Spacing configuration
  static const double letterSpawnMargin = 10.0; // Padding between letters
  static const double letterOverlapThreshold =
      5.0; // Max allowed overlap before considering blocked
}

// --- Main Game Class ---
class PinballLetterGame extends Forge2DGame<Forge2DWorld>
    with
        HasKeyboardHandlerComponents,
        HasCollisionDetection,
        DragCallbacks,
        TapCallbacks {
  final Random _random = Random();

  // Game state variables
  String _targetLetter = 'A';
  int _score = 0;
  int _lives = GameConfig.initialLives;
  double _currentFallingImpulse = GameConfig.initialFallingImpulse;
  double _currentPaddleWidth = GameConfig.initialPaddleWidth;
  bool _gameOver = false;
  bool _isGameStarted = false;

  // UI components
  late TextComponent targetLetterDisplay;
  late TextComponent scoreDisplay;
  late TextComponent livesDisplay;
  late TextComponent gameOverDisplay;
  late TextComponent startScreenTargetLetter; // For the initial big letter

  // Game components
  late PaddleComponent _paddle;
  late LetterSpawner _letterSpawner;
  late TimerComponent _difficultyTimer;
  double _currentSpawnInterval = GameConfig.initialSpawnInterval;

  PinballLetterGame()
    : super(
        zoom: 1.0,
        gravity: Vector2(0, 9.8), // Standard gravity for realistic falling
      );

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Align the camera to the top-left.
    // This makes the world coordinates match the screen coordinates.
    camera.viewfinder.anchor = Anchor.topLeft;

    // Initial game state setup
    _score = 0;
    _lives = GameConfig.initialLives;
    _currentFallingImpulse = GameConfig.initialFallingImpulse;
    _currentPaddleWidth = GameConfig.initialPaddleWidth;
    _gameOver = false;
    _isGameStarted = false;
    _currentSpawnInterval = GameConfig.initialSpawnInterval;

    // --- Add UI Components (HUD) ---
    targetLetterDisplay = TextComponent(
      text: 'Target: $_targetLetter',
      position: Vector2(10, 10),
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 24, color: Colors.blue),
      ),
    );
    scoreDisplay = TextComponent(
      text: 'Score: $_score',
      position: Vector2(size.x / 2, 10),
      anchor: Anchor.topCenter,
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 24, color: Colors.blue),
      ),
    );
    livesDisplay = TextComponent(
      text: 'Lives: $_lives',
      position: Vector2(size.x - 10, 10),
      anchor: Anchor.topRight,
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 24, color: Colors.red),
      ),
    );
    gameOverDisplay = TextComponent(
      text: 'GAME OVER!\nTap to Restart',
      position: Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
      textRenderer: TextPaint(
        style: const TextStyle(
          fontSize: 36,
          color: Colors.transparent, // Hidden initially
          fontWeight: FontWeight.bold,
        ),
      ),
      priority: 10, // Ensure it's on top
    );

    // The large letter shown at the start of the game
    startScreenTargetLetter = TextComponent(
      text: _targetLetter,
      position: Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
      scale: Vector2.all(4.0),
      textRenderer: TextPaint(
        style: const TextStyle(
          fontSize: 32,
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      priority: 20,
    );

    // Add UI components to the camera's viewport so they are not affected by camera movement.
    camera.viewport.add(targetLetterDisplay);
    camera.viewport.add(scoreDisplay);
    camera.viewport.add(livesDisplay);
    camera.viewport.add(gameOverDisplay);
    camera.viewport.add(startScreenTargetLetter);

    // Set the first target letter
    _updateTargetLetter(isFirstTime: true);

    // --- Add Game Components to the world ---
    _paddle = PaddleComponent(
      initialWidth: _currentPaddleWidth,
      yPos: size.y * GameConfig.paddleYPosition,
    );
    world.add(_paddle);

    world.add(Ground(yPos: size.y * GameConfig.groundYPosition));

    _letterSpawner = LetterSpawner(
      spawnInterval: _currentSpawnInterval,
      gameRef: this,
      gameWidth: size.x,
      letterSize: LetterComponent.defaultSize,
    );
    world.add(_letterSpawner);

    _difficultyTimer = TimerComponent(
      period: GameConfig.difficultyIncreaseInterval,
      repeat: true,
      onTick: _increaseDifficulty,
      autoStart: false,
    );
    world.add(_difficultyTimer);

    // Animate the first target letter, then start the game
    _animateNewTargetLetter();
  }

  void _animateNewTargetLetter({bool isRestart = false}) {
    startScreenTargetLetter.text = _targetLetter;
    startScreenTargetLetter.scale = Vector2.all(4.0);
    startScreenTargetLetter.position = Vector2(size.x / 2, size.y / 2);

    if (isRestart &&
        !camera.viewport.children.contains(startScreenTargetLetter)) {
      camera.viewport.add(startScreenTargetLetter);
    }

    startScreenTargetLetter.add(
      SequenceEffect(
        [
          ScaleEffect.to(
            Vector2.all(1.0),
            EffectController(duration: 0.5, curve: Curves.easeOut),
          ),
          MoveEffect.to(
            targetLetterDisplay.position +
                Vector2(
                  targetLetterDisplay.size.x / 2,
                  targetLetterDisplay.size.y / 2,
                ),
            EffectController(duration: 0.8, curve: Curves.easeInQuad),
          ),
          RemoveEffect(),
        ],
        onComplete: () {
          if (!_isGameStarted) {
            _isGameStarted = true;
            _letterSpawner.start();
            _difficultyTimer.timer.start();
          }
        },
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_gameOver) {
      return;
    }
    scoreDisplay.text = 'Score: $_score';
    livesDisplay.text = 'Lives: $_lives';
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (_gameOver) {
      _restartGame();
    }
  }

  String _generateRandomLetter() {
    String newLetter;
    do {
      newLetter =
          GameConfig.alphabet[_random.nextInt(GameConfig.alphabet.length)];
    } while (newLetter == _targetLetter); // Ensure new letter is different
    return newLetter;
  }

  // Generates a new target letter and updates the UI
  void _updateTargetLetter({bool isFirstTime = false}) {
    _targetLetter = isFirstTime ? 'A' : _generateRandomLetter();
    targetLetterDisplay.text = 'Target: $_targetLetter';
  }

  String generateLetterContent(bool isTarget) {
    if (isTarget) {
      return _targetLetter;
    } else {
      return _generateRandomLetter();
    }
  }

  void _increaseDifficulty() {
    if (_gameOver) return;

    _currentFallingImpulse = min(
      GameConfig.maxFallingImpulse,
      _currentFallingImpulse + GameConfig.impulseIncreaseRate,
    );

    _currentPaddleWidth = max(
      GameConfig.minPaddleWidth,
      _currentPaddleWidth - GameConfig.paddleShrinkRate,
    );
    _paddle.updateWidth(_currentPaddleWidth);

    _currentSpawnInterval = max(
      GameConfig.minSpawnInterval,
      _currentSpawnInterval - GameConfig.spawnIntervalDecreaseRate,
    );

    _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
  }

  void incrementScore(int amount) {
    _score += amount;
    // Get a new target letter on successful catch
    _updateTargetLetter();
  }

  void loseLife() {
    if (_gameOver) return; // Prevent losing lives after game over

    _lives--;

    // --- VISUAL FEEDBACK FOR LOSING A LIFE ---
    // 1. Shake the camera
    camera.viewfinder.add(
      MoveByEffect(
        Vector2(5, 0),
        EffectController(duration: 0.05, alternate: true, repeatCount: 4),
      ),
    );

    // 2. Shake the lives display
    livesDisplay.add(
      SequenceEffect([
        MoveEffect.by(Vector2(-2, 0), EffectController(duration: 0.05)),
        MoveEffect.by(Vector2(4, 0), EffectController(duration: 0.05)),
        MoveEffect.by(Vector2(-2, 0), EffectController(duration: 0.05)),
      ]),
    );

    if (_lives <= 0) {
      _endGame();
    }
  }

  void _endGame() {
    _gameOver = true;
    _letterSpawner.pause();
    _difficultyTimer.timer.pause();

    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(
        fontSize: 36,
        color: Colors.red,
        fontWeight: FontWeight.bold,
      ),
    );

    // Use world.children because letters are in the world
    world.children.whereType<LetterComponent>().forEach((letter) {
      letter.add(RemoveEffect());
    });
  }

  void _restartGame() {
    // Reset game state
    _gameOver = false;
    _score = 0;
    _lives = GameConfig.initialLives;
    _currentFallingImpulse = GameConfig.initialFallingImpulse;
    _currentPaddleWidth = GameConfig.initialPaddleWidth;
    _currentSpawnInterval = GameConfig.initialSpawnInterval;

    // Reset UI
    _updateTargetLetter(
      isFirstTime: true,
    ); // Reset to 'A' or a new random letter
    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(fontSize: 36, color: Colors.transparent),
    );

    // Reset paddle
    _paddle.updateWidth(GameConfig.initialPaddleWidth);
    _paddle.body.setTransform(
      Vector2(size.x / 2, size.y * GameConfig.paddleYPosition),
      0,
    );

    // Reset spawner and difficulty
    _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
    _letterSpawner.start();
    _difficultyTimer.timer.start();

    // Show the new target animation
    _animateNewTargetLetter(isRestart: true);
  }
}

// --- Letter Spawner Component ---
class LetterSpawner extends Component {
  final PinballLetterGame gameRef;
  final double gameWidth;
  final double letterSize;
  late TimerComponent _timer;

  final List<double> _occupiedSlots = [];

  LetterSpawner({
    required double spawnInterval,
    required this.gameRef,
    required this.gameWidth,
    required this.letterSize,
  }) {
    _timer = TimerComponent(
      period: spawnInterval,
      repeat: true,
      onTick: _attemptSpawn,
      autoStart: false,
    );
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(_timer);
  }

  void updateSpawnInterval(double newInterval) {
    _timer.timer.limit = newInterval;
  }

  void start() => _timer.timer.start();
  void pause() => _timer.timer.pause();

  void _attemptSpawn() {
    if (gameRef._gameOver || !gameRef._isGameStarted) return;

    final double spawnAreaLeft =
        LetterComponent.defaultSize / 2 + GameConfig.letterSpawnMargin;
    final double spawnAreaRight =
        gameWidth -
        (LetterComponent.defaultSize / 2 + GameConfig.letterSpawnMargin);
    final double effectiveSpawnWidth = spawnAreaRight - spawnAreaLeft;

    final int maxSlots =
        (effectiveSpawnWidth / (letterSize + GameConfig.letterSpawnMargin))
            .floor();
    if (maxSlots <= 0) return;

    List<double> possibleXPositions = [];
    for (int i = 0; i < maxSlots; i++) {
      possibleXPositions.add(
        spawnAreaLeft + i * (letterSize + GameConfig.letterSpawnMargin),
      );
    }

    possibleXPositions.shuffle(gameRef._random);

    double? spawnX;
    for (final x in possibleXPositions) {
      bool isOccupied = false;
      for (final occupiedX in _occupiedSlots) {
        if ((x - occupiedX).abs() <
            letterSize + GameConfig.letterOverlapThreshold) {
          isOccupied = true;
          break;
        }
      }
      if (!isOccupied) {
        spawnX = x;
        break;
      }
    }

    if (spawnX != null) {
      final bool isTarget = gameRef._random.nextDouble() < 0.35;
      final String content = gameRef.generateLetterContent(isTarget);
      final LetterComponent newLetter = LetterComponent(
        content: content,
        isTarget: isTarget,
        initialImpulseY: gameRef._currentFallingImpulse,
      );
      newLetter.startPosition = Vector2(spawnX, 0);
      gameRef.world.add(newLetter);

      _occupiedSlots.add(spawnX);
      newLetter.add(
        TimerComponent(
          period: 0.5,
          onTick: () => _occupiedSlots.remove(spawnX),
          removeOnFinish: true,
        ),
      );
    }
  }
}

// --- Paddle Component ---
class PaddleComponent extends BodyComponent<PinballLetterGame>
    with KeyboardHandler, DragCallbacks {
  final double initialWidth;
  final double yPos;
  double currentWidth;
  final double height = 10.0;
  final double speed = 300.0;

  final Vector2 _movementDirection = Vector2.zero();

  PaddleComponent({required this.initialWidth, required this.yPos})
    : currentWidth = initialWidth,
      super(priority: 5);

  @override
  Body createBody() {
    final worldHalfWidth = (currentWidth / 2) / game.camera.viewfinder.zoom;
    final worldHalfHeight = (height / 2) / game.camera.viewfinder.zoom;

    final shape = PolygonShape();
    shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);

    // =================================================================
    // CRITICAL FIX: The paddle is now a solid object, not a sensor.
    // =================================================================
    final fixtureDef = FixtureDef(
      shape,
      restitution: 0.5, // Add some bounciness
      // By not setting `isSensor: true`, it defaults to a solid object.
    );

    final bodyDef = BodyDef(
      type: BodyType.kinematic,
      position: Vector2(game.size.x / 2, yPos),
    );

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  void updateWidth(double newWidth) {
    body.destroyFixture(body.fixtures.first);
    currentWidth = newWidth;
    final worldHalfWidth = (currentWidth / 2) / game.camera.viewfinder.zoom;
    final worldHalfHeight = (height / 2) / game.camera.viewfinder.zoom;

    final shape = PolygonShape();
    shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);

    // =================================================================
    // CRITICAL FIX: The new fixture must also be solid.
    // =================================================================
    final fixtureDef = FixtureDef(shape, restitution: 0.5);
    body.createFixture(fixtureDef);
  }

  @override
  void update(double dt) {
    super.update(dt);
    body.linearVelocity.x = _movementDirection.x * speed;

    final halfWidth = currentWidth / 2;
    if (body.position.x - halfWidth < 0) {
      body.setTransform(Vector2(halfWidth, body.position.y), 0);
      body.linearVelocity.x = 0;
    } else if (body.position.x + halfWidth > game.size.x) {
      body.setTransform(Vector2(game.size.x - halfWidth, body.position.y), 0);
      body.linearVelocity.x = 0;
    }
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (event is KeyDownEvent) {
      if (keysPressed.contains(LogicalKeyboardKey.arrowLeft)) {
        _movementDirection.x = -1;
        return true;
      } else if (keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
        _movementDirection.x = 1;
        return true;
      }
    } else if (event is KeyUpEvent) {
      if (!keysPressed.contains(LogicalKeyboardKey.arrowLeft) &&
          !keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
        _movementDirection.x = 0;
      }
    }
    return true;
  }

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: currentWidth,
      height: height,
    );
    final paint = Paint()..color = Colors.blue.shade700;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      paint,
    );
  }

  @override
  bool onDragUpdate(DragUpdateEvent event) {
    final newX = body.position.x + event.localDelta.x;
    final halfWidth = currentWidth / 2;

    if (newX - halfWidth >= 0 && newX + halfWidth <= game.size.x) {
      body.setTransform(Vector2(newX, body.position.y), 0);
    }
    return false;
  }
}

// --- Falling Letter Component ---
class LetterComponent extends BodyComponent<PinballLetterGame>
    with ContactCallbacks {
  final String content;
  final bool isTarget;
  final double initialImpulseY;
  static const double defaultSize = 40.0;
  final double size = defaultSize;
  late Vector2 startPosition;

  LetterComponent({
    required this.content,
    required this.isTarget,
    required this.initialImpulseY,
  }) : super(priority: 0);

  @override
  Body createBody() {
    final worldHalfSize = (size / 2) / game.camera.viewfinder.zoom;

    final shape = PolygonShape();
    shape.setAsBox(worldHalfSize, worldHalfSize, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(
      shape,
      density: 1.0,
      friction: 0.0,
      restitution: 0.1,
    );

    final bodyDef = BodyDef(type: BodyType.dynamic, position: Vector2.zero());

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    body.setTransform(startPosition, 0);
    body.applyLinearImpulse(Vector2(0, initialImpulseY));
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Rule #3 and #4: Letter goes past the paddle
    if (body.position.y > game.size.y * GameConfig.groundYPosition + size / 2) {
      // Rule #3: Lose a life ONLY if a TARGET letter is missed
      if (isTarget) {
        game.loseLife();
      }
      // Rule #4: Non-target letters are removed with no penalty
      add(RemoveEffect());
    }
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()
      ..color = isTarget ? Colors.green.shade400 : Colors.orange.shade200;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size,
      height: size,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      paint,
    );

    final textPaint = TextPaint(
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: isTarget ? Colors.white : Colors.black87,
      ),
    );
    final offset = textPaint.toTextPainter(content).size;
    textPaint.render(
      canvas,
      content,
      Vector2(-offset.width / 2, -offset.height / 2 + 2),
    );
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PaddleComponent) {
      if (isTarget) {
        game.incrementScore(10);
        add(
          SequenceEffect([
            ScaleEffect.to(
              Vector2.all(0.0),
              EffectController(duration: 0.2, curve: Curves.easeIn),
            ),
            RemoveEffect(),
          ]),
        );
      } else {
        game.loseLife();
        add(
          SequenceEffect([
            OpacityEffect.to(0, EffectController(duration: 0.3)),
            RemoveEffect(),
          ]),
        );
      }
    }
  }
}

// --- Ground Component (invisible for collision detection) ---
class Ground extends BodyComponent<PinballLetterGame> {
  final double yPos;
  Ground({required this.yPos});

  @override
  Body createBody() {
    final worldGameWidth = game.size.x / game.camera.viewfinder.zoom;
    final shape = EdgeShape()..set(Vector2(0, 0), Vector2(worldGameWidth, 0));
    final fixtureDef = FixtureDef(shape, isSensor: true);
    final bodyDef = BodyDef(type: BodyType.static, position: Vector2(0, yPos));
    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }
}
