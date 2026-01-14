#!/usr/bin/env python3
"""
AI-Powered News Categorization Script

This script scans the Firestore newsArticles collection for articles
with missing categories and uses Claude AI to generate suitable categories.
"""

import firebase_admin
from firebase_admin import credentials, firestore
import anthropic
import os
import sys
from typing import List, Dict

# Define available categories
AVAILABLE_CATEGORIES = [
    "Latest News",
    "Research Papers",
    "Tool Updates",
    "Machine Learning",
    "Natural Language Processing",
    "Computer Vision",
    "AI Ethics",
    "Industry News",
    "Tutorials",
    "General AI"
]

def initialize_firebase():
    """Initialize Firebase Admin SDK"""
    try:
        # Check if already initialized
        firebase_admin.get_app()
    except ValueError:
        # Initialize with default credentials
        # Make sure GOOGLE_APPLICATION_CREDENTIALS environment variable is set
        # or place your service account key JSON file in the project root
        cred_path = os.environ.get('GOOGLE_APPLICATION_CREDENTIALS')

        if cred_path and os.path.exists(cred_path):
            cred = credentials.Certificate(cred_path)
            firebase_admin.initialize_app(cred)
            print(f"✓ Firebase initialized with credentials from: {cred_path}")
        else:
            # Try default initialization
            firebase_admin.initialize_app()
            print("✓ Firebase initialized with default credentials")

    return firestore.client()

def get_articles_without_category(db) -> List[Dict]:
    """Fetch all news articles that are missing a category"""
    articles_ref = db.collection('newsArticles')
    articles = []

    # Get all articles
    docs = articles_ref.stream()

    for doc in docs:
        data = doc.to_dict()
        # Check if category is missing or empty
        if not data.get('category') or data.get('category', '').strip() == '':
            articles.append({
                'id': doc.id,
                'title': data.get('title', ''),
                'summary': data.get('summary', ''),
                'content': data.get('content', ''),
                'data': data
            })

    return articles

def generate_category(client: anthropic.Anthropic, article: Dict) -> str:
    """Use Claude AI to generate a suitable category for the article"""

    # Create a prompt for Claude
    prompt = f"""Analyze this AI/tech news article and assign it to ONE of the following categories:

{', '.join(AVAILABLE_CATEGORIES)}

Article Title: {article['title']}

Article Summary: {article['summary']}

Article Content (first 500 chars): {article['content'][:500]}

Based on the content, which single category fits best? Reply with ONLY the category name, nothing else."""

    try:
        message = client.messages.create(
            model="claude-3-5-sonnet-20241022",
            max_tokens=50,
            messages=[
                {"role": "user", "content": prompt}
            ]
        )

        category = message.content[0].text.strip()

        # Validate that the category is in our list
        if category in AVAILABLE_CATEGORIES:
            return category
        else:
            # Try to find a close match
            category_lower = category.lower()
            for valid_cat in AVAILABLE_CATEGORIES:
                if valid_cat.lower() in category_lower or category_lower in valid_cat.lower():
                    return valid_cat

            # Default to General AI if no match
            print(f"  ⚠ AI suggested '{category}' which is not in our list. Using 'General AI'")
            return "General AI"

    except Exception as e:
        print(f"  ✗ Error generating category: {e}")
        return "General AI"

def update_article_category(db, article_id: str, category: str) -> bool:
    """Update the category field in Firestore"""
    try:
        db.collection('newsArticles').document(article_id).update({
            'category': category
        })
        return True
    except Exception as e:
        print(f"  ✗ Error updating article {article_id}: {e}")
        return False

def main():
    """Main execution function"""
    print("=" * 60)
    print("AI-Powered News Article Categorization")
    print("=" * 60)
    print()

    # Check for Anthropic API key
    api_key = os.environ.get('ANTHROPIC_API_KEY')
    if not api_key:
        print("✗ Error: ANTHROPIC_API_KEY environment variable not set")
        print("  Please set it with: export ANTHROPIC_API_KEY='your-api-key'")
        sys.exit(1)

    # Initialize services
    print("Initializing services...")
    db = initialize_firebase()
    client = anthropic.Anthropic(api_key=api_key)
    print("✓ Anthropic API initialized")
    print()

    # Fetch articles without categories
    print("Fetching articles without categories...")
    articles = get_articles_without_category(db)

    if not articles:
        print("✓ All articles already have categories!")
        return

    print(f"✓ Found {len(articles)} articles without categories")
    print()

    # Process each article
    success_count = 0
    for i, article in enumerate(articles, 1):
        print(f"[{i}/{len(articles)}] Processing: {article['title'][:60]}...")

        # Generate category using AI
        category = generate_category(client, article)
        print(f"  → AI suggested category: '{category}'")

        # Update in Firestore
        if update_article_category(db, article['id'], category):
            print(f"  ✓ Updated successfully")
            success_count += 1

        print()

    # Summary
    print("=" * 60)
    print(f"Categorization complete!")
    print(f"Successfully updated: {success_count}/{len(articles)} articles")
    print("=" * 60)

if __name__ == "__main__":
    main()
