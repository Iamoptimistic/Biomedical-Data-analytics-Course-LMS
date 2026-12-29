# PRIMA Analytics LMS — Biomedical Data Analytics

A dark-themed, 15-week learning management system starter using GitHub Pages, Supabase Auth, Postgres, Row Level Security, and one Supabase Edge Function.

## Included
- Participant sign-in using an administrator-issued access code + PIN.
- Participant dashboard and 15-week course outline.
- Weekly video, live-session and learning-resource links.
- Sequential unlocking: a participant must complete the previous lesson AND record attendance before the next week opens.
- Participant attendance check-in using a weekly code announced during the live session.
- Admin dashboard for participant creation, week content, attendance codes, CSV export, and certificate approval.
- Certificate request workflow; an administrator must approve before the certificate is displayed.
- Responsive dark theme and reserved logo area.

## Before you publish
This is a functional starter, not a substitute for a security review. Test with dummy accounts before enrolling real participants. A participant's lesson completion is self-attested (the button is not proof that a video was watched). Attendance codes should be changed for every session and shared only during the live class. The browser app uses the Supabase anon key only; never add the service-role key to frontend files or GitHub.

## 1. Create Supabase project
1. Create a project at https://supabase.com.
2. In Project Settings → API, copy the Project URL and anon/public key.
3. Open `js/config.js` in this repository and replace `YOUR_SUPABASE_PROJECT_URL` and `YOUR_SUPABASE_ANON_KEY`.
4. Open SQL Editor in Supabase. Paste the complete contents of `database/schema.sql` and run it.

## 2. Create the administrator account
1. In Supabase → Authentication → Users, choose Add user / Create new user.
2. Create an account with email `prima-admin@prima.invalid` and a strong password (at least 8 characters). If the dashboard requires email confirmation, mark the user as confirmed. This email is an internal login identifier; the administrator signs in through the LMS using the access code below.
3. Copy the new user's UUID from Authentication → Users.
4. In SQL Editor, run the following after replacing the UUID:

```sql
update public.profiles
set role = 'admin', full_name = 'Dr. Mobolaji Abdulateef Ayoola', access_code = 'PRIMA-ADMIN'
where id = 'PASTE-ADMIN-USER-UUID-HERE';
```

5. Sign in at your LMS login page with access code `PRIMA-ADMIN` and the password you created. The admin account uses the same code + PIN interface, but has administrator permissions.

## 3. Deploy the participant-creation Edge Function
The admin dashboard creates participant Auth users securely through this function. The Supabase service-role key stays on Supabase and is never placed in GitHub.

Install the Supabase CLI, sign in, and link your project:

```bash
npm install -g supabase
supabase login
supabase link --project-ref YOUR_PROJECT_REF
supabase functions deploy create-participant
```

The hosted Supabase project supplies `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions. If your deployment setup does not inject them automatically, set them as function secrets in the Supabase dashboard/CLI. Never commit secrets.

## 4. Publish with GitHub Pages
1. Create a GitHub repository named `prima-analytics-lms`.
2. Upload all files and folders from this project, preserving the directory structure.
3. Open repository Settings → Pages.
4. Set Source to Deploy from a branch, Branch `main`, folder `/ (root)`, then Save.
5. Wait for deployment. The site URL will look like `https://YOUR-GITHUB-USERNAME.github.io/prima-analytics-lms/`.

## 5. First-time admin workflow
1. Sign in using the admin access code and PIN you created in Supabase Auth.
2. In Administration, create each participant with a unique access code and PIN (minimum 8 characters).
3. Edit each week's title, description, video embed URL, live-session URL, and optional material URL.
4. Before a live session, set a fresh attendance code for that week and share it during the session only.
5. Review pending certificate requests and approve eligible participants.

## 6. Video URL format
For YouTube, use an embed URL such as `https://www.youtube.com/embed/VIDEO_ID`. The app also converts ordinary YouTube watch and youtu.be URLs to an embed URL. Vimeo links are supported. Use a provider that permits embedding.

## 7. Database and security notes
- `profiles.role` controls administrator privileges; do not let participants update their own profile role.
- RLS is enabled on all application tables.
- Participant progress and attendance writes are performed through security-definer RPC functions that validate the authenticated user and progression rules.
- Attendance codes are stored as bcrypt hashes in a separate table with no participant read policy; they are not exposed through the course-content API.
- Certificate issuance is administrator-approved. The certificate number is unique.
- The app currently requires all 15 attendance sessions and all 15 lesson completions before a participant can request a certificate; the administrator then approves it.
- The certificate page has a print-to-PDF workflow. Add your logo file to `assets/` and update the certificate markup when ready.

## 8. Important production improvements
Before a large cohort, consider adding: rate limiting for sign-in and attendance attempts, attendance code expiry, audit logs, password/PIN reset workflow, verified certificate lookup page, backups, and a formal review of the SQL policies and Edge Function. GitHub Pages is static hosting; Supabase is the backend and has its own free-tier quotas.
