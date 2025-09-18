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
        body: Center(
          child: AspectRatio(
            aspectRatio: 9 / 16, // Typical phone portrait aspect ratio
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

    // Initial game state setup
    _targetLetter = _generateRandomLetter();
    _score = 0;
    _lives = GameConfig.initialLives;
    _currentFallingImpulse = GameConfig.initialFallingImpulse;
    _currentPaddleWidth = GameConfig.initialPaddleWidth;
    _gameOver = false;
    _isGameStarted = false;
    _currentSpawnInterval = GameConfig.initialSpawnInterval;

    // --- Start Screen Target Letter ---
    startScreenTargetLetter = TextComponent(
      text: _targetLetter,
      position: Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
      scale: Vector2.all(4.0), // Big initial letter
      textRenderer: TextPaint(
        style: const TextStyle(
          fontSize: 32, // Base font size
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      priority: 20, // Render above almost everything
    );
    add(startScreenTargetLetter);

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

    add(targetLetterDisplay);
    add(scoreDisplay);
    add(livesDisplay);
    add(gameOverDisplay);

    // --- Add Game Components ---
    // Paddle (horizontal movement controlled by user)
    _paddle = PaddleComponent(
      initialWidth: _currentPaddleWidth,
      yPos: size.y * GameConfig.paddleYPosition,
    );
    add(_paddle);

    // Ground (detects missed items)
    add(Ground(yPos: size.y * GameConfig.groundYPosition));

    // Letter Spawner (handles spawning logic and collision avoidance)
    _letterSpawner = LetterSpawner(
      spawnInterval: _currentSpawnInterval,
      gameRef: this, // Pass game reference
      gameWidth: size.x,
      letterSize: LetterComponent.defaultSize, // Pass default letter size
    );
    add(_letterSpawner);

    // Difficulty Timer
    _difficultyTimer = TimerComponent(
      period: GameConfig.difficultyIncreaseInterval,
      repeat: true,
      onTick: _increaseDifficulty,
      autoStart: false,
    );
    add(_difficultyTimer);

    // Animate initial target letter, then start the game
    startScreenTargetLetter.add(
      SequenceEffect(
        [
          ScaleEffect.to(
            Vector2.all(1.0), // Shrink to normal size
            EffectController(duration: 0.5, curve: Curves.easeOut),
          ),
          MoveEffect.to(
            targetLetterDisplay.position +
                Vector2(
                  targetLetterDisplay.size.x / 2,
                  targetLetterDisplay.size.y / 2,
                ), // Move to HUD position
            EffectController(duration: 0.8, curve: Curves.easeInQuad),
          ),
          RemoveEffect(), // Remove the big component
        ],
        onComplete: () {
          _isGameStarted = true;
          _letterSpawner.start(); // Start spawning letters
          _difficultyTimer.timer.start(); // Start increasing difficulty
        },
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_gameOver) {
      // Pause game updates when game over, except for visual elements
      return;
    }
    // Update HUD text
    scoreDisplay.text = 'Score: $_score';
    livesDisplay.text = 'Lives: $_lives';
  }

  @override
  void onTapUp(TapUpEvent event) {
    // Changed 'info' to 'event' for consistency
    if (_gameOver) {
      _restartGame();
    }
  }

  String _generateRandomLetter() {
    return GameConfig.alphabet[_random.nextInt(GameConfig.alphabet.length)];
  }

  String _generateRandomContent(bool isTarget) {
    if (isTarget) {
      return _targetLetter;
    } else {
      String letter = _generateRandomLetter();
      while (letter == _targetLetter) {
        letter = _generateRandomLetter();
      }
      return letter;
    }
  }

  void _increaseDifficulty() {
    if (_gameOver) return;

    // Increase falling impulse
    _currentFallingImpulse = min(
      GameConfig.maxFallingImpulse,
      _currentFallingImpulse + GameConfig.impulseIncreaseRate,
    );

    // Shrink paddle length
    _currentPaddleWidth = max(
      GameConfig.minPaddleWidth,
      _currentPaddleWidth - GameConfig.paddleShrinkRate,
    );
    _paddle.updateWidth(_currentPaddleWidth);

    // Decrease spawn interval
    _currentSpawnInterval = max(
      GameConfig.minSpawnInterval,
      _currentSpawnInterval - GameConfig.spawnIntervalDecreaseRate,
    );

    // Update the spawner's interval
    _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
  }

  void incrementScore(int amount) {
    // Renamed to public
    _score += amount;
  }

  void loseLife() {
    // Renamed to public
    _lives--;
    if (_lives <= 0) {
      _endGame();
    }
  }

  void _endGame() {
    _gameOver = true;
    _letterSpawner.pause();
    _difficultyTimer.timer.pause();

    // Show game over message
    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(
        fontSize: 36,
        color: Colors.red,
        fontWeight: FontWeight.bold,
      ),
    );

    // Remove all letters
    children.whereType<LetterComponent>().forEach((letter) {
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
    _targetLetter = _generateRandomLetter(); // New target for new game

    // Reset UI
    targetLetterDisplay.text = 'Target: $_targetLetter';
    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(
        fontSize: 36,
        color: Colors.transparent, // Hide game over message
        fontWeight: FontWeight.bold,
      ),
    );

    // Reset paddle
    _paddle.updateWidth(GameConfig.initialPaddleWidth); // Reset paddle width
    _paddle.body.setTransform(
      Vector2(size.x / 2, size.y * GameConfig.paddleYPosition),
      0,
    ); // Reset paddle position

    // Reset spawner and difficulty
    _letterSpawner.updateSpawnInterval(_currentSpawnInterval);
    _letterSpawner.start();
    _difficultyTimer.timer.start();

    // Spawn a new target letter effect for the start of the new game
    startScreenTargetLetter.text = _targetLetter;
    startScreenTargetLetter.scale = Vector2.all(4.0);
    startScreenTargetLetter.position = Vector2(size.x / 2, size.y / 2);
    add(startScreenTargetLetter); // Re-add for the animation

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
          _isGameStarted = true;
          _letterSpawner.start();
          _difficultyTimer.timer.start();
        },
      ),
    );
  }
}

// --- Letter Spawner Component ---
class LetterSpawner extends Component {
  final PinballLetterGame gameRef; // Reference to the main game
  final double gameWidth;
  final double letterSize;
  late TimerComponent _timer;

  final List<double> _occupiedSlots =
      []; // To keep track of occupied X positions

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
      autoStart: false, // Started by game after intro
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

    // Calculate available horizontal slots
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
      // Calculate center X for each slot
      possibleXPositions.add(
        spawnAreaLeft + i * (letterSize + GameConfig.letterSpawnMargin),
      );
    }

    // Shuffle to pick random slot
    possibleXPositions.shuffle(gameRef._random);

    double? spawnX;
    for (final x in possibleXPositions) {
      bool isOccupied = false;
      // Check if this slot overlaps with existing letters currently at the top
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
      final String content = gameRef._generateRandomContent(isTarget);
      final LetterComponent newLetter = LetterComponent(
        content: content,
        isTarget: isTarget,
        initialImpulseY: gameRef._currentFallingImpulse,
      );
      newLetter.startPosition = Vector2(
        spawnX,
        0,
      ); // Assign the found X position
      gameRef.add(newLetter); // Add to the main game

      // Add to occupied slots, remove when letter leaves the top area
      _occupiedSlots.add(spawnX);
      newLetter.add(
        TimerComponent(
          period: 0.5, // Remove from occupied slots after a short time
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
  final double speed = 300.0; // Pixels per second movement

  final Vector2 _movementDirection = Vector2.zero();

  PaddleComponent({required this.initialWidth, required this.yPos})
    : currentWidth = initialWidth,
      super(priority: 5); // Render above letters

  @override
  Body createBody() {
    final worldHalfWidth =
        (currentWidth / 2) /
        game.camera.viewfinder.zoom; // Convert to world units
    final worldHalfHeight =
        (height / 2) / game.camera.viewfinder.zoom; // Convert to world units

    final shape = PolygonShape();
    shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(shape)
      ..isSensor = true; // Only detect collisions, no physics response

    final bodyDef = BodyDef()
      ..type = BodyType
          .kinematic // Controlled by code, not physics engine
      ..position = Vector2(game.size.x / 2, yPos);

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  void updateWidth(double newWidth) {
    // Remove old fixture, create new with updated width
    body.destroyFixture(body.fixtures.first);
    currentWidth = newWidth;
    final worldHalfWidth = (currentWidth / 2) / game.camera.viewfinder.zoom;
    final worldHalfHeight = (height / 2) / game.camera.viewfinder.zoom;

    final shape = PolygonShape();
    shape.setAsBox(worldHalfWidth, worldHalfHeight, Vector2.zero(), 0);
    final fixtureDef = FixtureDef(shape)
      ..isSensor = true; // Only detect collisions, no physics response
    body.createFixture(fixtureDef);
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Move the paddle based on input
    body.linearVelocity.x = _movementDirection.x * speed;

    // Keep paddle within screen bounds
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
      center: Offset.zero, // Render relative to component's origin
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
  static const double defaultSize = 40.0; // Square size for letters
  final double size = defaultSize;
  late Vector2 startPosition; // Will be set by the spawner

  LetterComponent({
    required this.content,
    required this.isTarget,
    required this.initialImpulseY,
  }) : super(priority: 0); // Render below paddle

  @override
  Body createBody() {
    final worldHalfSize =
        (size / 2) / game.camera.viewfinder.zoom; // Convert to world units

    final shape = PolygonShape();
    shape.setAsBox(worldHalfSize, worldHalfSize, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(shape)
      ..density = 1.0
      ..friction = 0.0
      ..restitution = 0.1; // Small bounce for dynamic bodies

    final bodyDef = BodyDef()
      ..type = BodyType
          .dynamic // Affected by physics (gravity)
      ..position = Vector2.zero(); // Will be set by spawner after creation

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Set initial position and apply impulse after body is created
    body.setTransform(startPosition, 0);
    body.applyLinearImpulse(Vector2(0, initialImpulseY));
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Check if letter has gone below the ground line
    if (body.position.y > game.size.y * GameConfig.groundYPosition + size / 2) {
      // Only lose life if a TARGET letter is missed
      if (isTarget) {
        game.loseLife(); // Use the game's public method
        add(
          SequenceEffect([
            OpacityEffect.to(0, EffectController(duration: 0.3)),
            RemoveEffect(),
          ]),
        );
      } else {
        // Non-target letters falling past the ground do nothing
        add(RemoveEffect());
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()
      ..color = isTarget ? Colors.green.shade400 : Colors.orange.shade200;
    // Render relative to the body's origin (center)
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size,
      height: size,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      paint,
    );

    // Render the letter text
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
    ); // Center text
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PaddleComponent) {
      // Collision with paddle
      if (isTarget) {
        game.incrementScore(10); // Use the game's public method
        // Collected target, vanish with success effect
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
        game.loseLife(); // Use the game's public method
        // Collected wrong, vanish with penalty effect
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
    // Create an edge that spans the entire game width at the specified yPos
    // Convert game size to world units
    final worldGameWidth = game.size.x / game.camera.viewfinder.zoom;

    final shape = EdgeShape()
      ..set(
        Vector2(0, 0),
        Vector2(worldGameWidth, 0),
      ); // A line across the bottom

    final fixtureDef = FixtureDef(shape)
      ..isSensor =
          true; // Sensor: detects collision but doesn't react physically

    final bodyDef = BodyDef()
      ..type = BodyType.static
      ..position = Vector2(0, yPos); // Position the line at yPos

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }
}
