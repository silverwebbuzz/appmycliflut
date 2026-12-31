# Play Console answers

Checked against the app's code and privacy policy. Google may word a question differently.

## Store settings

| Field | Answer |
|---|---|
| App or game | App |
| Free or paid | Free (a free app cannot be made paid later) |
| Category | Medical |
| Email | hello@eclinicpro.com |
| Website | https://eclinicpro.com |
| Privacy policy | https://eclinicpro.com/privacy-policy |
| App ID | com.eclinicpro.eclinicpro_patient (permanent after the first upload) |

## App content

| Form | Answer |
|---|---|
| Sign in details | Yes, restricted. Add the reviewer number and code (text below) |
| Ads | Yes. The store shows affiliate products labelled "Ad" |
| Content rating | Not a game. Answer "No" for violence, sex, drugs and gambling. Say yes to buying physical goods and to users posting content (product reviews), if asked |
| Target age | 18 and over |
| Health apps | Healthcare services and management. Not a medical device |
| Government app | No |
| Financial features | None. Razorpay is only used to pay for store orders |
| News app | No |
| Advertising ID | No |

### Sign in details (previously "App access")

Is any part restricted? **Yes**. Username = `REVIEW_LOGIN_PHONE`, password = `REVIEW_LOGIN_CODE` from the server's `app/.env`. Never write the real values in this file.

```
1. Tap through the welcome screens to the sign-in page.
2. Enter the username above as the 10-digit mobile number (+91 is already filled in). Tap the button to get a code.
3. Enter the password above as the 6-digit code. The code is always the same. No WhatsApp message is sent.
This account opens every part of the app. No payment is needed.
Listed clinics are real, so please do not confirm a booking or place a store order.
```

## Data safety

- Does the app collect data? **Yes**
- Is all data encrypted in transit? **Yes**
- Can people create an account? **Yes**, with a phone number and a one-time code
- Delete account link: **https://eclinicpro.com/delete-account**

| Data type | Collected | Required? | Why |
|---|---|---|---|
| Name | Yes | Required | App functionality, account |
| Phone number | Yes | Required | App functionality, account |
| Email, address, other personal details | Yes | Optional | App functionality, account |
| Health information | Yes | Optional | App functionality |
| Photos | Yes | Optional | App functionality |
| Files and documents | Yes | Optional | App functionality |
| Approximate location | Yes | Optional | App functionality |
| Purchase history | Yes | Optional | App functionality |
| Other content from the user (reviews) | Yes | Optional | App functionality |
| App interactions (doctor pages viewed) | Yes | Required | Analytics |
| Device or other IDs (notification token) | Yes | Optional | App functionality |

- **Shared with others:** answer "No". Booking and order details go to the clinic or seller because the person asked for that, and Google does not count this as sharing. Google also excludes service providers.
- **Card and UPI details:** leave out. Razorpay collects them and the app never sees them.
- **Exact location, contacts, messages, crash logs:** No.
