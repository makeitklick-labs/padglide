# Security

Padglide holds the Accessibility permission. With it the app reads held modifier keys, key presses and the mouse button, holds the pointer during a gesture and posts key presses, scrolling and text. A flaw in the app is therefore worth reporting, even a small one.

## Report a vulnerability

Report it in private: open the repository's **Security** tab on GitHub and choose **Report a vulnerability**. Please do not open a public issue for it.

Say which version or commit you used, on which macOS, and how to reproduce it.

## What is covered

- The code in this repository, at the latest commit on `main`. There are no older versions that get fixes.
- Things of this kind: the app posts key presses or text that the layout does not ask for, it writes or sends data other than what the README lists under "Private by default", or a crafted `config.json` or imported file makes it run something the user did not set up.

Not covered: what a program can do that already runs as you and has the Accessibility permission itself.
