# Records JSON format

Chartwell reads one JSON file. See `sample.json` in this folder for a complete example (fake data).

## Top level

    patient    string   Name printed on the form (optional; can be overridden in the app)
    year       number   Optional, informational
    encounters array    Required. One object per visit

## Each encounter

    visit_id   string   Optional identifier, shown in search only
    date       string   Required, format yyyy-MM-dd (used for sorting and display)
    facility   string   Facility, clinic or department name. Visits with the same facility are grouped under one block on the form
    location   string   City/state, informational
    doctor     string   Provider name(s)
    address    string   Optional. Can be left empty; addresses typed into the app are saved on your Mac and take priority
    reason     string   Brief reason for the visit

Any missing field is treated as an empty string. Unknown fields are ignored.

## Privacy

Real records files should never be committed. The repo's .gitignore excludes private/, *Medical*.json and *Encounters*.json.

## Creating a records file

If your records are not already in this format, many patient portals let you view or download your visit history, and an AI assistant can help arrange that list into the schema above. This step is optional and happens entirely outside Chartwell, which never uploads or sends anything.

Before you do:

- Anything you give an assistant is seen by that service. Share only what you are comfortable sharing, and review its privacy settings.
- Assistants make mistakes. Check the result against your source, especially dates, provider names, and the number of visits.
- Fetching only new visits and merging them into a file you have already reviewed is safer than regenerating everything.

### Prompt template

Fill in the bracketed parts:

    I need my visit history formatted as a JSON file for a document tool. Use only what my records actually show. Do not guess, infer, or fill gaps.

    Scope: every encounter with a visit date from [START DATE] through [END DATE]. If you cannot see the full list, tell me what you could and could not access before the JSON.

    Output one JSON object in a single code block, in exactly this shape:

        {
          "patient": "[YOUR NAME]",
          "year": 2026,
          "encounters": [
            {
              "visit_id": "XX-2026-001",
              "date": "2026-01-06",
              "facility": "Riverside Family Clinic",
              "location": "Springfield, XX",
              "doctor": "Alex Example, M.D.",
              "address": "",
              "reason": "Follow-up visit."
            }
          ]
        }

    Rules:
    - date is YYYY-MM-DD, sorted oldest to newest. Number visit_id continuing from [LAST ID + 1].
    - facility is the clinic or department exactly as the encounter lists it.
    - doctor is every provider listed on the encounter, with credentials, separated by semicolons.
    - address stays "" unless the record shows a street address.
    - reason is one short factual sentence from the encounter's listed reason or appointment type. If none is listed, write "The encounter listing does not specify the reason."
    - Do not add diagnoses, test results, notes, or medications. Do not merge or skip encounters; list two on the same day separately.

    After the JSON, list anything you were unsure about.

Chartwell ignores fields it does not use, so extra fields such as a record count are harmless.
