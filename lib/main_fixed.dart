import 'dart:async';
import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(GameWidget(game: PinballLetterGame()));
}

// --- Game Configuration ---
class GameConfig {
  static const int initialLives = 3;
  static const double initialFallingSpeed = 3.0; // m/s
  static const double maxFallingSpeed = 15.0; // m/s
  static const double speedIncreaseRate = 0.5; // m/s per increase interval

  static const double initialPaddleWidth = 200.0; // pixels
  static const double minPaddleWidth = 80.0; // pixels (approx 2x letter width)
  static const double paddleShrinkRate = 10.0; // pixels per shrink interval

  static const double itemSpawnInterval = 1.5; // seconds
  static const double difficultyIncreaseInterval = 10.0; // seconds

  static const double paddleYPosition = 0.85; // % of screen height from top
  static const double groundYPosition = 0.95; // % of screen height from top

  static const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
}

// --- Main Game Class ---
class PinballLetterGame extends Forge2DGame<Forge2DWorld>
    with HasKeyboardHandlerComponents, HasCollisionDetection {
  final Random _random = Random();

  // Game state variables
  String _targetLetter = 'A';
  int _score = 0;
  int _lives = GameConfig.initialLives;
  double _currentFallingSpeed = GameConfig.initialFallingSpeed;
  double _currentPaddleWidth = GameConfig.initialPaddleWidth;
  bool _gameOver = false;
  bool _isGameOverVisible = false;

  // UI components
  late TextComponent targetLetterDisplay;
  late TextComponent scoreDisplay;
  late TextComponent livesDisplay;
  late TextComponent gameOverDisplay;

  // Game components
  late PaddleComponent _paddle;
  late TimerComponent _itemSpawnTimer;
  late TimerComponent _difficultyTimer;

  PinballLetterGame()
    : super(zoom: 1.0, gravity: Vector2(0, 9.8)); // Standard gravity

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Initial game state setup
    _targetLetter = _generateRandomLetter();
    _score = 0;
    _lives = GameConfig.initialLives;
    _currentFallingSpeed = GameConfig.initialFallingSpeed;
    _currentPaddleWidth = GameConfig.initialPaddleWidth;
    _gameOver = false;
    _isGameOverVisible = false;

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
      position: Vector2(size.x / 2 - 50, 10),
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 24, color: Colors.blue),
      ),
    );
    livesDisplay = TextComponent(
      text: 'Lives: $_lives',
      position: Vector2(size.x - 120, 10),
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 24, color: Colors.red),
      ),
    );
    gameOverDisplay = TextComponent(
      text: 'GAME OVER! Tap to Restart',
      position: Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
      textRenderer: TextPaint(
        style: const TextStyle(
          fontSize: 36,
          color: Colors.transparent,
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

    // Item Spawner
    _itemSpawnTimer = TimerComponent(
      period: GameConfig.itemSpawnInterval,
      repeat: true,
      onTick: _spawnLetter,
    );
    add(_itemSpawnTimer);

    // Difficulty Timer
    _difficultyTimer = TimerComponent(
      period: GameConfig.difficultyIncreaseInterval,
      repeat: true,
      onTick: _increaseDifficulty,
    );
    add(_difficultyTimer);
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

    // Update game over display visibility
    if (_isGameOverVisible != _gameOver) {
      _isGameOverVisible = _gameOver;
      gameOverDisplay.textRenderer = TextPaint(
        style: TextStyle(
          fontSize: 36,
          color: _isGameOverVisible ? Colors.red : Colors.transparent,
          fontWeight: FontWeight.bold,
        ),
      );
    }
  }

  void onTapDown(TapDownEvent info) {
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

  void _spawnLetter() {
    if (_gameOver) return;

    final bool isTarget = _random.nextDouble() < 0.4; // 40% chance of target
    final String content = _generateRandomContent(isTarget);

    final LetterComponent letter = LetterComponent(
      content: content,
      isTarget: isTarget,
      initialVelocityY: _currentFallingSpeed,
    );

    // Random X position at the top
    final double letterSize = letter.size;
    final double startX =
        _random.nextDouble() * (size.x - letterSize) + letterSize / 2;
    letter.body.setTransform(Vector2(startX, 0), 0); // Spawn at the very top
    add(letter);
  }

  void _increaseDifficulty() {
    if (_gameOver) return;

    // Increase falling speed
    _currentFallingSpeed = min(
      GameConfig.maxFallingSpeed,
      _currentFallingSpeed + GameConfig.speedIncreaseRate,
    );

    // Shrink paddle length
    _currentPaddleWidth = max(
      GameConfig.minPaddleWidth,
      _currentPaddleWidth - GameConfig.paddleShrinkRate,
    );
    _paddle.updateWidth(_currentPaddleWidth);

    print(
      'Difficulty Increased! Speed: $_currentFallingSpeed, Paddle Width: $_currentPaddleWidth',
    );
  }

  void _incrementScore(int amount) {
    _score += amount;
  }

  void _loseLife() {
    _lives--;
    if (_lives <= 0) {
      _endGame();
    }
  }

  void _endGame() {
    _gameOver = true;
    _itemSpawnTimer.timer.pause();
    _difficultyTimer.timer.pause();
    _isGameOverVisible = true;
    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(
        fontSize: 36,
        color: Colors.red,
        fontWeight: FontWeight.bold,
      ),
    );

    // Remove all letters
    children.whereType<LetterComponent>().forEach(
      (letter) => letter.removeFromParent(),
    );
  }

  void _restartGame() {
    _gameOver = false;
    _score = 0;
    _lives = GameConfig.initialLives;
    _currentFallingSpeed = GameConfig.initialFallingSpeed;
    _currentPaddleWidth = GameConfig.initialPaddleWidth;
    _targetLetter = _generateRandomLetter(); // New target for new game
    _isGameOverVisible = false;

    targetLetterDisplay.text = 'Target: $_targetLetter';
    gameOverDisplay.textRenderer = TextPaint(
      style: const TextStyle(
        fontSize: 36,
        color: Colors.transparent,
        fontWeight: FontWeight.bold,
      ),
    );

    _paddle.updateWidth(GameConfig.initialPaddleWidth); // Reset paddle width
    _paddle.body.setTransform(
      Vector2(size.x / 2, size.y * GameConfig.paddleYPosition),
      0,
    ); // Reset paddle position

    _itemSpawnTimer.timer.start();
    _difficultyTimer.timer.start();
  }
}

// --- Paddle Component ---
class PaddleComponent extends BodyComponent<PinballLetterGame>
    with KeyboardHandler {
  final double initialWidth;
  final double yPos;
  double currentWidth;
  final double height = 20.0;
  final double speed = 200.0; // Pixels per second movement

  Vector2 _movementDirection = Vector2.zero();

  PaddleComponent({required this.initialWidth, required this.yPos})
    : currentWidth = initialWidth,
      super(priority: 5); // Render above letters

  @override
  Body createBody() {
    final shape = PolygonShape();
    shape.setAsBox(currentWidth / 2, height / 2, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(shape)
      ..density = 1.0
      ..friction = 0.5
      ..restitution = 0.1; // Little bounce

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
    final shape = PolygonShape();
    shape.setAsBox(currentWidth / 2, height / 2, Vector2.zero(), 0);
    final fixtureDef = FixtureDef(shape)
      ..density = 1.0
      ..friction = 0.5
      ..restitution = 0.1;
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
    // Draw the paddle directly (Forge2D debug draw can be enabled, but custom render is better)
    final rect = Rect.fromCenter(
      center: Offset(0, 0), // Render relative to component's origin
      width: currentWidth,
      height: height,
    );
    final paint = Paint()..color = Colors.blue.shade700;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      paint,
    );
  }
}

// --- Falling Letter Component ---
class LetterComponent extends BodyComponent<PinballLetterGame>
    with ContactCallbacks {
  final String content;
  final bool isTarget;
  final double initialVelocityY; // To control initial falling speed
  final double size = 40.0; // Square size for letters

  LetterComponent({
    required this.content,
    required this.isTarget,
    required this.initialVelocityY,
  }) : super(priority: 0); // Render below paddle

  @override
  Body createBody() {
    final shape = PolygonShape();
    shape.setAsBox(size / 2, size / 2, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(shape)
      ..density = 1.0
      ..friction = 0.3
      ..restitution = 0.5; // Bounciness

    final bodyDef = BodyDef()
      ..type = BodyType
          .dynamic // Affected by physics
      ..position =
          Vector2.zero() // Will be set by game in spawnLetter
      ..linearVelocity = Vector2(
        0,
        initialVelocityY,
      ); // Initial downward velocity

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  @override
  void onMount() {
    super.onMount();
    // Set initial linear velocity after body is created
    body.linearVelocity = Vector2(0, initialVelocityY);
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Check if letter has gone below the ground line
    if (body.position.y > game.size.y * GameConfig.groundYPosition + size / 2) {
      game._loseLife();
      removeFromParent();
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
        game._incrementScore(10);
        // Play success sound/animation
        print('Collected Target: $content!');
      } else {
        game._loseLife();
        // Play penalty sound/animation
        print('Collected Wrong: $content!');
      }
      removeFromParent(); // Remove letter after interaction
    }
  }
}

// --- Ground Component (invisible for collision detection) ---
class Ground extends BodyComponent<PinballLetterGame> {
  final double yPos;
  Ground({required this.yPos});

  @override
  Body createBody() {
    final shape = EdgeShape()
      ..set(Vector2(0, 0), Vector2(game.size.x, 0)); // A line across the bottom

    final fixtureDef = FixtureDef(shape)
      ..isSensor =
          true; // Sensor: detects collision but doesn't react physically

    final bodyDef = BodyDef()
      ..type = BodyType.static
      ..position = Vector2(0, yPos); // Position the line at yPos

    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }
}
