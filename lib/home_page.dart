import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  static List<Widget> _pages = <Widget>[
    DashboardPage(),
    Center(child: Text('Settings Page Content')),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _pages.elementAt(_selectedIndex)),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.amber[800],
        onTap: _onItemTapped,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.pushNamed(context, '/details');
        },
        child: Icon(Icons.add),
        tooltip: 'Enter Details',
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      // Lets the last row scroll clear of the floating button.
      padding: const EdgeInsets.only(bottom: 88.0),
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.0),
            color: colors.surfaceContainerHighest,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Dr. Namanmeet Singh',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8.0),
                Text(
                  'Specialties: Obstetrics, Gynecology',
                  style: TextStyle(fontSize: 16, color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.0),
          _buildCardRow(
            _buildDashboardCard(
              context,
              Icons.list_alt,
              'Patient List',
              'View all patients under your care.',
            ),
            _buildDashboardCard(
              context,
              Icons.calendar_today,
              'Appointments',
              'Manage and view your appointments.',
            ),
          ),
          _buildCardRow(
            _buildDashboardCard(
              context,
              Icons.message,
              'Messages',
              'Check your messages and notifications.',
            ),
            _buildDashboardCard(
              context,
              Icons.analytics,
              'Reports',
              'Generate and view reports.',
            ),
          ),
        ],
      ),
    );
  }

  // Cards are as tall as their text needs, and both in a row match.
  Widget _buildCardRow(Widget left, Widget right) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[Expanded(child: left), Expanded(child: right)],
      ),
    );
  }

  Widget _buildDashboardCard(BuildContext context, IconData icon, String title, String subtitle) {
    return Card(
      margin: EdgeInsets.all(8.0),
      elevation: 5.0,
      child: InkWell(
        onTap: () {
          // Implement navigation or action
          print('$title card tapped');
        },
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Column(
            children: <Widget>[
              Icon(icon, size: 40.0, color: Colors.blueGrey),
              SizedBox(height: 12.0),
              Text(
                title,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8.0),
              Text(
                subtitle,
                style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
