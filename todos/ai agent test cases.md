# Firebase App Testing Agent — Test Cases for FamoriaMobile

These test cases are formatted to match the **Add a test case** dialog in the Firebase Console (**App Distribution > App Testing agent**), following [Firebase's App Testing agent guidelines](https://firebase.google.com/docs/app-distribution/android/app-testing-agent?hl=en&authuser=0#test-cases).

> **Note on Login Credentials:**  
> Because you have already configured login credentials in the Firebase App Testing agent settings, the agent will automatically use them to sign in when needed. Test Case 1 can also be used as a **Prerequisite test case** for the other tests so every flow starts from the authenticated Home screen.
>
> **Note on Bottom Navigation:**  
> FamoriaMobile's bottom navigation bar uses **icon-only tabs** (from left to right: **Home**, **Albums**, **Add Memory (+)**, **Store**, **Profile**). The `Hint (optional)` fields below explicitly guide the agent to these icons for higher reliability.

---

## Test Case 1: Verify Home Screen Loads After Login

- **Test title:** `Verify Home Screen Loads After Login`
- **Prerequisite test case (optional):** *(Leave empty — None)*

### Step 1
- **Goal:** `Wait for the app to sign in with the provided credentials and load the Home screen.`
- **Hint (optional):** `If the "Welcome back" login screen appears, wait for automatic sign-in or tap the login button after credentials are entered.`
- **Final screen assertion:** `The Home screen is visible with a search bar showing "Search your memories..." and the bottom navigation bar at the bottom of the screen.`

---

## Test Case 2: Search Memories on Home Timeline

- **Test title:** `Search Memories on Home Timeline`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Tap the search bar at the top of the Home screen and type "family".`
- **Hint (optional):** `The search bar has the placeholder text "Search your memories...". After typing, dismiss the on-screen keyboard if needed.`
- **Final screen assertion:** `The text "family" is entered in the search bar, and the timeline updates to show matching memories or the "No memories yet" empty state.`

### Step 2
- **Goal:** `Clear the search bar so the full timeline is restored.`
- **Hint (optional):** `Tap inside the search bar and delete the typed text, then hide the keyboard.`
- **Final screen assertion:** `The search bar shows the placeholder "Search your memories..." again without any errors.`

---

## Test Case 3: Browse and Filter Albums by Category

- **Test title:** `Browse and Filter Albums by Category`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Navigate to the Albums screen.`
- **Hint (optional):** `Tap the second icon from the left in the bottom navigation bar (the photo library / albums icon).`
- **Final screen assertion:** `The Albums screen is visible, displaying the "Albums" heading and a "Search your memories..." search bar.`

### Step 2
- **Goal:** `Select a different category tab if category tabs are shown, or search for an album.`
- **Hint (optional):** `Look for horizontal category tabs above the "Albums" heading (such as "All", "General", "Vacations", or "Family") and tap one.`
- **Final screen assertion:** `The subtitle below "Albums" updates to reflect the selected category collections, and no error message is displayed.`

---

## Test Case 4: Create a New Album

- **Test title:** `Create a New Album`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Open the Albums screen and tap the floating "+" button to open the Create Album modal.`
- **Hint (optional):** `Tap the second icon from the left in the bottom navigation bar to open Albums, then tap the "+" button at the bottom-right corner.`
- **Final screen assertion:** `The Create Album bottom sheet/modal is open on screen with an album name input field.`

### Step 2
- **Goal:** `Enter "QA Test Album" as the album name and submit to create the album.`
- **Hint (optional):** `Type "QA Test Album" into the album name field, close the keyboard so the create/save button is visible, and tap the create button.`
- **Final screen assertion:** `The Create Album modal closes, returning to the Albums screen, and "QA Test Album" appears in the albums list without any error.`

---

## Test Case 5: Explore Famoria Store Features

- **Test title:** `Explore Famoria Store Features`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Navigate to the Famoria Store screen.`
- **Hint (optional):** `Tap the fourth icon from the left in the bottom navigation bar (the shopping bag icon).`
- **Final screen assertion:** `The "Famoria Store" heading is visible on screen along with feature cards including "AI Magic Enhance", "Custom Calendars", and "Photo Collages".`

### Step 2
- **Goal:** `Tap on the "Custom Calendars" card to open the template selection screen.`
- **Hint (optional):** `Scroll down slightly if "Custom Calendars" is partially off-screen, then tap the card.`
- **Final screen assertion:** `The template selection screen for calendars is displayed and loads without crashing or showing an error.`

---

## Test Case 6: View Profile and Statistics

- **Test title:** `View Profile and Statistics`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Navigate to the Profile screen.`
- **Hint (optional):** `Tap the rightmost icon in the bottom navigation bar (the person/profile icon).`
- **Final screen assertion:** `The Profile screen is visible showing the user's initials avatar, email address, the "Statistics" card (with "Photos", "Albums", "Favorites"), and menu options including "Manage Groups", "Manage Members", "Settings", "Switch Family", and "Logout".`

---

## Test Case 7: Open Settings and Change Appearance

- **Test title:** `Open Settings and Change Appearance`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Open the Settings screen from the Profile tab.`
- **Hint (optional):** `Tap the rightmost icon in the bottom navigation bar to go to Profile, scroll down if needed, and tap "Settings".`
- **Final screen assertion:** `The Settings screen is visible with the "FAMILY" section ("Switch Family") and the "APPEARANCE" section.`

### Step 2
- **Goal:** `Switch the app theme in the Appearance section.`
- **Hint (optional):** `Scroll down if needed under "APPEARANCE" and tap a theme option (for example, Dark or Light).`
- **Final screen assertion:** `The selected theme option updates visually and the app UI reflects the chosen appearance without errors.`

---

## Test Case 8: Open Switch Family and Create Family Dialog

- **Test title:** `Open Switch Family and Create Family Dialog`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Navigate to the Switch Family screen from Profile.`
- **Hint (optional):** `Tap the rightmost icon in the bottom navigation bar to open Profile, scroll down if needed, and tap "Switch Family".`
- **Final screen assertion:** `The "Switch Family" screen is visible with a "+" button in the top-right app bar and the list of families (or empty state).`

### Step 2
- **Goal:** `Tap the "+" button in the top-right corner to open the Create New Family dialog.`
- **Hint (optional):** `The "+" icon is in the top-right of the AppBar.`
- **Final screen assertion:** `A dialog titled "Create New Family" is visible with a "Family Name" input field, a "Cancel" button, and a "Create" button.`

---

## Test Case 9: Open Add Memory Screen & Validate Form

- **Test title:** `Open Add Memory Screen and Validate Form`
- **Prerequisite test case (optional):** `Verify Home Screen Loads After Login`

### Step 1
- **Goal:** `Open the Add Memory upload screen.`
- **Hint (optional):** `Tap the center "+" circle icon in the bottom navigation bar.`
- **Final screen assertion:** `The Add Memory screen is visible with input fields for "Title of this memory", "Location", "Date", and "Tell us more...".`

### Step 2
- **Goal:** `Fill in the memory title and description fields.`
- **Hint (optional):** `Enter "Family Picnic" into "Title of this memory" and "Sunny afternoon at the park" into "Tell us more...". Dismiss the keyboard afterwards.`
- **Final screen assertion:** `The entered title and description text are visible in their respective fields on the Add Memory screen.`
