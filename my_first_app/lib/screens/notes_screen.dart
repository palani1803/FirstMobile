import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

/// Main notes screen shown after the user signs in.
class NoteScreen extends StatefulWidget {
  const NoteScreen({super.key});

  @override
  State<NoteScreen> createState() => _NoteScreenState();
}

class _NoteScreenState extends State<NoteScreen> {
  final TextEditingController _controller = TextEditingController();
  late final DatabaseReference _dbRef;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _dbRef = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: 'https://my-first-app-27cc7-default-rtdb.firebaseio.com',
    ).ref('notes');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _currentUserLabel() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return '';
    final displayName = user.displayName;
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    return user.email ?? '';
  }

  Future<void> _saveNote() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    final author = _currentUserLabel();

    setState(() => _isLoading = true);
    try {
      await _dbRef.push().set({
        'content': text,
        'author': author.isNotEmpty ? author : 'Unknown',
        'userEmail': user?.email ?? '',
        'timestamp': DateTime.now().toIso8601String(),
      });

      _controller.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Note saved to Firebase!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final userLabel = _currentUserLabel();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Firebase Live Notes'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (userLabel.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: const Icon(Icons.person, size: 18),
                  label: Text('Signed in as $userLabel'),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Type a message or note',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _saveNote(),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveNote,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Live Data from Firebase:',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<DatabaseEvent>(
                stream: _dbRef.onValue,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final data = snapshot.data?.snapshot.value;
                  if (data == null) {
                    return const Center(
                      child: Text('No notes yet! Type one above to save.'),
                    );
                  }

                  final notesMap = Map<dynamic, dynamic>.from(data as Map);
                  final notes = notesMap.entries.map((e) {
                    final value = Map<dynamic, dynamic>.from(e.value as Map);
                    final authorName = value['author']?.toString() ?? '';
                    final email = value['userEmail']?.toString() ?? '';
                    return {
                      'id': e.key,
                      'content': value['content']?.toString() ?? '',
                      'author': authorName.isNotEmpty ? authorName : email,
                      'timestamp': value['timestamp']?.toString() ?? '',
                    };
                  }).toList();

                  notes.sort(
                    (a, b) => b['timestamp']!.compareTo(a['timestamp']!),
                  );

                  return ListView.builder(
                    itemCount: notes.length,
                    itemBuilder: (context, index) {
                      final item = notes[index];
                      final dateText = item['timestamp']!.split('T').first;
                      final author = item['author']!;
                      final subtitleText = author.isNotEmpty
                          ? '$dateText • $author'
                          : dateText;

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.cloud_done),
                          ),
                          title: Text(item['content']!),
                          subtitle: Text(
                            subtitleText,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () {
                              _dbRef.child(item['id'] as String).remove();
                            },
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
