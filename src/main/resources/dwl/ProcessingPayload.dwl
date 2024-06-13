%dw 2.0
output application/json
---
{
    "date_from":((if(isEmpty(payload)) [] else payload) filter ((item) -> item.status == "Complete"))[0].dates.to default (Mule::p('process.defaults.fromDate')),
    "date_to": (now() >> "Africa/Johannesburg") as String {format: "yyyy-MM-dd'T'HH:mm:ss"},
    "include": Mule::p('process.defaults.include') splitBy ",",
    "select": [
        {
            "resource": "Practitioner",
            "parameters": [
                {
                    "parameter": "is-active",
                    "value": "yes"
                }
            ]
        },
        {
            "resource": "Patient",
            "parameters": [
                {
                    "basedOn": "healthcloud-get-based-on-patient-list",
                    "parameter": "identifier"
                },
                {
                    "parameter": "identifier-type",
                    "value": "IdNumber"
                }
            ],
            "filters": [
                {
                    "element": "deceasedBoolean",
                    "operator": "empty"
                },
                {
                    "element": "deceasedDateTime",
                    "operator": "empty"
                }
            ]
        },
        {
            "resource": "Consent",
            "parameters": [
                {
                    "basedOn": "healthcloud-get-based-on-impilo-list",
                    "parameter": "patient"
                }
            ]
        },
        {
            "resource": "Encounter",
            "parameters": [
                {
                    "basedOn": "healthcloud-get-based-on-impilo-list",
                    "parameter": "patient"
                },
                {
                    "parameter": "status",
                    "value": "In-Progress,Finished"
                }
            ]
        },
        {
            "resource": "Organization",
            "parameters": [
                {
                    "parameter": "type",
                    "value": "pay,prov,adm"
                },
                {
                    "parameter": "accessOnly",
                    "value": "no"
                }
            ]
        },
        {
            "resource": "Location",
            "parameters": [
                {
                    "parameter": "type",
                    "value": "Theatre,Ward,Room,Bed"
                }
            ]
        }
    ]
}