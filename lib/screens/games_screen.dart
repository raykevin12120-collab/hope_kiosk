import 'dart:math';
import 'package:flutter/material.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Games'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Word Search'),
              Tab(text: 'Crossword'),
              Tab(text: 'Sudoku'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_WordSearchGame(), _CrosswordGame(), _SudokuGame()],
        ),
      ),
    );
  }
}

// ─── Word Search ─────────────────────────────────────────────────────────────
class _WordSearchGame extends StatefulWidget {
  const _WordSearchGame();

  @override
  State<_WordSearchGame> createState() => _WordSearchGameState();
}

class _WordSearchGameState extends State<_WordSearchGame> {
  static const _words = ['HOPE', 'FAITH', 'LOVE', 'GRACE', 'PEACE', 'TRUTH'];
  static const _gridSize = 8;
  late List<List<String>> _grid;
  late Set<String> _found;
  final _selected = <_Cell>[];

  @override
  void initState() {
    super.initState();
    _found = {};
    _grid = _buildGrid();
  }

  List<List<String>> _buildGrid() {
    final rand = Random(42);
    final grid = List.generate(_gridSize, (_) => List.filled(_gridSize, ''));
    for (final word in _words) {
      final dir = rand.nextInt(3); // 0=right, 1=down, 2=diag
      int row, col;
      bool fits;
      int attempts = 0;
      do {
        row = rand.nextInt(_gridSize);
        col = rand.nextInt(_gridSize);
        fits = switch (dir) {
          0 => col + word.length <= _gridSize,
          1 => row + word.length <= _gridSize,
          _ => row + word.length <= _gridSize && col + word.length <= _gridSize,
        };
        attempts++;
      } while (!fits && attempts < 100);
      if (!fits) continue;
      for (int i = 0; i < word.length; i++) {
        final r = dir == 1 || dir == 2 ? row + i : row;
        final c = dir == 0 || dir == 2 ? col + i : col;
        grid[r][c] = word[i];
      }
    }
    for (int r = 0; r < _gridSize; r++) {
      for (int c = 0; c < _gridSize; c++) {
        if (grid[r][c].isEmpty) {
          grid[r][c] = String.fromCharCode(65 + rand.nextInt(26));
        }
      }
    }
    return grid;
  }

  void _toggleCell(int row, int col) {
    setState(() {
      final cell = _Cell(row, col);
      if (_selected.contains(cell)) {
        _selected.remove(cell);
      } else {
        _selected.add(cell);
        // Check if selected cells form a word
        final letters = _selected.map((c) => _grid[c.row][c.col]).join();
        for (final word in _words) {
          if (word == letters && word.length == _selected.length) {
            _found.add(word);
            _selected.clear();
            break;
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: _words.map((w) {
              final found = _found.contains(w);
              return Chip(
                label: Text(
                  w,
                  style: TextStyle(
                    decoration: found ? TextDecoration.lineThrough : null,
                    color: found ? Colors.green : null,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _gridSize,
                childAspectRatio: 1,
              ),
              itemCount: _gridSize * _gridSize,
              itemBuilder: (context, index) {
                final row = index ~/ _gridSize;
                final col = index % _gridSize;
                final isSelected = _selected.contains(_Cell(row, col));
                return GestureDetector(
                  onTap: () => _toggleCell(row, col),
                  child: Container(
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _grid[row][col],
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Cell {
  final int row;
  final int col;
  const _Cell(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      other is _Cell && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

// ─── Crossword ───────────────────────────────────────────────────────────────
class _CrosswordGame extends StatefulWidget {
  const _CrosswordGame();

  @override
  State<_CrosswordGame> createState() => _CrosswordGameState();
}

class _CrosswordGameState extends State<_CrosswordGame> {
  static const _clues = {
    '1 Across': {'word': 'NOAH', 'clue': 'Built the ark'},
    '2 Down': {'word': 'ADAM', 'clue': 'First man'},
    '3 Across': {'word': 'MARY', 'clue': 'Mother of Jesus'},
  };

  final _answers = <String, String>{};

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Bible Crossword',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ..._clues.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(
                    '${entry.value['clue']}:',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: TextField(
                    textCapitalization: TextCapitalization.characters,
                    maxLength: entry.value['word']!.length,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      counterText: '',
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: _answers[entry.key] == entry.value['word']
                          ? Colors.green.shade100
                          : null,
                    ),
                    onChanged: (val) {
                      setState(() => _answers[entry.key] = val.toUpperCase());
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${entry.value['word']!.length} letters)',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ─── Sudoku ──────────────────────────────────────────────────────────────────
class _SudokuGame extends StatefulWidget {
  const _SudokuGame();

  @override
  State<_SudokuGame> createState() => _SudokuGameState();
}

class _SudokuGameState extends State<_SudokuGame> {
  late List<List<int?>> _board;
  final _fixed = <_Cell>{};

  static const _puzzle = [
    [5, 3, 0, 0, 7, 0, 0, 0, 0],
    [6, 0, 0, 1, 9, 5, 0, 0, 0],
    [0, 9, 8, 0, 0, 0, 0, 6, 0],
    [8, 0, 0, 0, 6, 0, 0, 0, 3],
    [4, 0, 0, 8, 0, 3, 0, 0, 1],
    [7, 0, 0, 0, 2, 0, 0, 0, 6],
    [0, 6, 0, 0, 0, 0, 2, 8, 0],
    [0, 0, 0, 4, 1, 9, 0, 0, 5],
    [0, 0, 0, 0, 8, 0, 0, 7, 9],
  ];

  @override
  void initState() {
    super.initState();
    _board = List.generate(9, (r) {
      final row = <int?>[];
      for (int c = 0; c < 9; c++) {
        final val = _puzzle[r][c];
        row.add(val > 0 ? val : null);
        if (val > 0) {
          _fixed.add(_Cell(r, c));
        }
      }
      return row;
    });
  }

  bool _isComplete() {
    for (var row in _board) {
      if (row.contains(null)) return false;
    }
    // Basic validation: check rows and columns
    for (int i = 0; i < 9; i++) {
      final rowSet = <int>{};
      final colSet = <int>{};
      for (int j = 0; j < 9; j++) {
        if (_board[i][j] == null || _board[j][i] == null) return false;
        rowSet.add(_board[i][j]!);
        colSet.add(_board[j][i]!);
      }
      if (rowSet.length != 9 || colSet.length != 9) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 9,
              childAspectRatio: 1,
            ),
            itemCount: 81,
            itemBuilder: (context, index) {
              final row = index ~/ 9;
              final col = index % 9;
              final val = _board[row][col];
              final isFixed = _fixed.contains(_Cell(row, col));

              final borderColor = theme.dividerColor.withAlpha(100);
              final rightBorder = (col + 1) % 3 == 0 && col != 8 ? 2.0 : 0.5;
              final bottomBorder = (row + 1) % 3 == 0 && row != 8 ? 2.0 : 0.5;

              return GestureDetector(
                onTap: isFixed ? null : () => _showPicker(row, col),
                child: Container(
                  margin: const EdgeInsets.all(0.5),
                  decoration: BoxDecoration(
                    color: isFixed
                        ? theme.colorScheme.surfaceContainerHighest
                        : null,
                    border: Border(
                      right: BorderSide(color: borderColor, width: rightBorder),
                      bottom: BorderSide(
                        color: borderColor,
                        width: bottomBorder,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    val?.toString() ?? '',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: isFixed ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_isComplete())
          const Padding(
            padding: EdgeInsets.all(8),
            child: Chip(
              label: Text('🎉 Complete!'),
              backgroundColor: Colors.green,
            ),
          ),
      ],
    );
  }

  void _showPicker(int row, int col) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pick a number'),
        content: SizedBox(
          width: 240,
          height: 100,
          child: GridView.count(
            crossAxisCount: 5,
            children: List.generate(9, (i) {
              final num = i + 1;
              return TextButton(
                onPressed: () {
                  setState(() => _board[row][col] = num);
                  Navigator.of(ctx).pop();
                },
                child: Text('$num', style: const TextStyle(fontSize: 20)),
              );
            }),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _board[row][col] = null);
              Navigator.of(ctx).pop();
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}
