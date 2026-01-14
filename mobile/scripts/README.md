# News Article Categorization Script

This script automatically categorizes news articles in your Firestore database that are missing categories using Claude AI.

## Prerequisites

1. Python 3.7 or higher
2. Firebase Admin SDK credentials (service account key)
3. Anthropic API key

## Setup

### 1. Install Python Dependencies

```bash
cd scripts
pip install -r requirements.txt
```

### 2. Set Up Firebase Credentials

Download your Firebase service account key JSON file:

1. Go to Firebase Console → Project Settings → Service Accounts
2. Click "Generate New Private Key"
3. Save the JSON file securely

Set the environment variable:

```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/your/service-account-key.json"
```

### 3. Set Up Anthropic API Key

Get your API key from the [Anthropic Console](https://console.anthropic.com/) and set it:

```bash
export ANTHROPIC_API_KEY="your-anthropic-api-key"
```

## Usage

Run the script from the scripts directory:

```bash
python3 categorize_news.py
```

The script will:
1. Connect to your Firestore database
2. Find all news articles without a category
3. Use Claude AI to analyze each article and suggest an appropriate category
4. Update the Firestore database with the generated categories

## Available Categories

The script uses these predefined categories:
- Latest News
- Research Papers
- Tool Updates
- Machine Learning
- Natural Language Processing
- Computer Vision
- AI Ethics
- Industry News
- Tutorials
- General AI

## Output

The script provides detailed progress information:
```
============================================================
AI-Powered News Article Categorization
============================================================

Initializing services...
✓ Firebase initialized with credentials from: /path/to/key.json
✓ Anthropic API initialized

Fetching articles without categories...
✓ Found 5 articles without categories

[1/5] Processing: OpenAI Announces GPT-5 with Revolutionary Features...
  → AI suggested category: 'Latest News'
  ✓ Updated successfully

...

============================================================
Categorization complete!
Successfully updated: 5/5 articles
============================================================
```

## Troubleshooting

### Error: ANTHROPIC_API_KEY environment variable not set
Make sure you've exported the API key:
```bash
export ANTHROPIC_API_KEY="your-key"
```

### Error: Firebase initialization failed
Ensure your service account key path is correct:
```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/key.json"
```

### Error: Permission denied
Make sure your Firebase service account has the necessary permissions (Firestore read/write access).

## Customization

To add more categories, edit the `AVAILABLE_CATEGORIES` list in `categorize_news.py`:

```python
AVAILABLE_CATEGORIES = [
    "Latest News",
    "Research Papers",
    "Your Custom Category",
    # Add more categories here
]
```
