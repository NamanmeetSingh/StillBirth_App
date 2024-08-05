import 'package:flutter/material.dart';

class DetailsPage extends StatefulWidget {
  @override
  _DetailsPageState createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  final _formKey = GlobalKey<FormState>();
  String name = '';
  String pregnancyDetails = '';
  String diseases = '';

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      // Make the API call to submit details
      bool isSubmitted = await submitDetails(name, pregnancyDetails, diseases);
      if (isSubmitted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Details submitted successfully')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Submission failed')));
      }
    }
  }

  Future<bool> submitDetails(String name, String pregnancyDetails, String diseases) async {
    // Replace with your API call
    await Future.delayed(Duration(seconds: 2));
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Enter Details'),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: () {
              Navigator.pushReplacementNamed(context, '/');
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: <Widget>[
              TextFormField(
                decoration: InputDecoration(labelText: 'Name'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your name';
                  }
                  return null;
                },
                onSaved: (value) {
                  name = value!;
                },
              ),
              TextFormField(
                decoration: InputDecoration(labelText: 'Pregnancy Details'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your pregnancy details';
                  }
                  return null;
                },
                onSaved: (value) {
                  pregnancyDetails = value!;
                },
              ),
              TextFormField(
                decoration: InputDecoration(labelText: 'Diseases'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter any diseases';
                  }
                  return null;
                },
                onSaved: (value) {
                  diseases = value!;
                },
              ),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: _submit,
                child: Text('Submit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
