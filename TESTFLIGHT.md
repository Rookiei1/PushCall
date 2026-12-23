# PushCall internal testing

Use Actions → TestFlight on main as the repository owner. Run diagnose first to check App Store Connect app 6851235269 and the existing distribution identity. Then run bootstrap once for the App Store profile. Run release for each upload. Check processing and internal tester access in App Store Connect. This workflow does not submit for sale or invite external testers.

Repository secrets: ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (PEM), SIGNING_STORE_URL (SSH), SIGNING_DEPLOY_KEY (read-only SSH key), SIGNING_CERTIFICATE_ID, MATCH_PASSWORD_NEXT (match on signing-assets-v2). Never commit these values. Use a separate private signing repository.

Test on a compatible iPhone with iOS 26.1 or later. Check camera permission, rep accuracy, locked-screen alarm and cancellation after meeting the goal.
