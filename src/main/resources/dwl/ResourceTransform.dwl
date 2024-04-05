import * from dw::core::Strings

fun transform(op : "Organization", resource) = resource
fun transform(op : "Location", resource) = resource
fun transform(op : "Practitioner", resource) = resource
fun transform(op : "PractitionerRole", resource) = resource
fun transform(op : "Patient", resource) = resource
fun transform(op : "RelatedPerson", resource) = resource
fun transform(op : "Encounter", resource) = resource
fun transform(op : "Consent", resource) = resource

fun fix(op : "Organization", resources) = resources
/*
fun fix(op : "Location", resources) = resources map (r) -> do {
	var hospitalUnitIdentifier = (r.resource.identifier filter (f) -> f.system == "http://lifehealthcare.impilo.hospital-unit-id")[0] 
	var identifiers = (r.resource.identifier filter (f) -> f.system != "http://lifehealthcare.impilo.hospital-unit-id") default []
	---
	((r - "resource")) ++ ("resource": {} ++ (((managingOrganization(hospitalUnitIdentifier,null))++ {"identifier": identifiers} ) ++ ((r.resource - "identifier" - "managingOrganization"))))
}
*/

fun fix(op : "Location", resources) = resources map (r) -> do {
	var hospitalUnitIdentifier = (r.resource.identifier filter (f) -> f.system == "http://lifehealthcare.impilo.hospital-unit-id")[0] 
	var identifiers = (r.resource.identifier filter (f) -> f.system != "http://lifehealthcare.impilo.hospital-unit-id") default []
	---
	((r - "resource")) ++ ("resource": {} ++ partOf(r.resource, "http://lifehealthcare.impilo.hospital-unit-id", hospitalUnitIdentifier.value )  ++ (((managingOrganization(hospitalUnitIdentifier,null))++ {"identifier": identifiers} ) ++ ((r.resource - "identifier" - "managingOrganization" - "partOf" - "name")) ++ {"name": r.resource.id} ))
}

fun fix(op : "Practitioner", resources) = resources map (r) -> (r - "resource") ++ {"resource": addCommunication(r.resource)}

fun fix(op : "Patient", resources) = resources map (r) -> do {
    var zaId = createSouthAfricaId(r.resource, "http://lifehealthcare.impilo.south-african-id")
    var identifiers = if(!isEmpty(zaId)) (r.resource.identifier default []) << zaId else (r.resource.identifier default [])
---
	(r - "resource") ++ {"resource": 
	({"identifier": (identifiers << createImpiloPatient(r.resource)) << createImpiloEntityId(r.resource) } 
		++ (addCommunication(r.resource) - "identifier"))}
}

fun fix(op : "PractitionerRole", resources) = flatten(resources map (r) -> do {
	var orgIdentifierValue = (r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-governing-body-identity")[0].value default ""
    var orgRef = ("http://lifehealthcare.impilo.practice-identifier/" ++ (r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-identifier").value[0]) default ""
	---
    [({
    	"resource": {
            "resourceType": "Organization",
            "id": orgIdentifierValue,
		    "identifier": 
		    	(r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-identifier"),
		    "active": true,
		    "type": [
		      {
		        "coding": [
		          {
		            "code": "Practice",
		            "userSelected": false
		          }
		        ],
		        "text": "Practice"
		      }
		    ],
		    "name": (if(!isEmpty(r.resource.text))
		    		    r.resource.text
		    	    else "Practice Nr. - " ++ orgIdentifierValue
		    ),
		    "telecom": r.resource.telecom
		  }
    }),
    
    ("resource": {}
    ++
    (r.resource - "identifier" - "organization")
    ++
    {
        "organization": {
            "reference": orgRef,
            "identifier": {
                    "system": "urn:custom:sourcesystem:fhirid",
                    "value": "urn:organization:impilo:"   ++ orgIdentifierValue
                },
            "display": (if(!isEmpty(r.resource.text))
		    		    	r.resource.text
		    	    	else "Practice Nr. - " ++ orgIdentifierValue)
        }
    }
    )
    ]
})

fun fix(op : "Encounter", resources) = flatten(resources map (r) -> (
    [{
    "resource":
        r.resource - "class"  - "subject" - "participant" - "identifier" - "diagnosis" - "location"
        // Clean identifiers
        ++ {
            "identifier": r.resource.identifier map ((i) -> 
                i - "type"
            )
        }
        // Add class system
        ++ {
            "class" : (r.resource.class ++ {"system": "http://lifehealthcare.impilo.encounter-class"})
        }
        // Add type
        ++ {
            "type": [
                {
                    "coding": [
                    {
                        "system": "http://lifehealthcare.impilo.encounter-type",
                        "code": r.resource.class.code,
                        "display": r.resource.class.display
                    }
                    ],
                    "text": r.resource.class.display
                }
            ],
        }
        //subject identifier to reference
        ++ {
            "subject": {
                "reference": "urn:patient:impilo:" ++ r.resource.subject.identifier.value
            }
        }
        //participant type.code++system, participant individual identifier to reference
        ++ {
            "participant": (r.resource.participant filter (!("Member,Guarantor" contains $."type"[0].text))) map ((participant) ->
                {
                    "type": [
                        {
                        "coding": [
                            {
                                "code": participant."type"[0].coding[0].code,
                                "display": participant."type"[0].text,
                                "system": "http://lifehealthcare.impilo.encounter-participant-type"
                            }
                        ],
                        "text": participant."type"[0].text
                        }
                    ],
                    "individual": {
                        "reference": "urn:practitioner:impilo:" ++ participant.individual.identifier.value
                    }
                }
            )
        }
        // serviceProvider from LAST location
        ++ {
            "serviceProvider": {
                "reference": r.resource.location[-1].location.reference,
                "type": "http://lifehealthcare.impilo.hospital-unit-resource-id"
            }
        }
    }]
    // Add conditions
    ++ buildConditions(r.resource)
    // Add procedures
    ++ buildProcedures(r.resource)
))

fun fix(op : "RelatedPerson", resources) = resources
fun fix(op : "Procedure", resources) = resources
fun fix(op : "Observation", resources) = resources
fun fix(op : "Condition", resources) = resources
fun fix(op : "QuestionnaireResponse", resources) = resources

fun fix(op : "Consent", resources) = resources map (r) -> do {
    var consentType = upper(substring(r.resource.category[0].coding[0].code, 0, 3))
    var status = if(r.resource.status == "active") "Signed" else "Rejected" 
    ---
    { "resource" : {
        "resourceType" : "Consent",
        "id": r.resource.patient.identifier.value ++ "_" ++ consentType,
        "status" : status,
        "subject": {
            	"reference": "urn:patient:impilo:" ++ r.resource.patient.identifier.value,
                "display": r.resource.patient.display
            },
        "date" : r.resource.dateTime,
        "regulatoryBasis" : [{
            "coding" : [{
	            "system" : "urn:consent:global:code",
	            "code" : "urn:consent:global:" ++ consentType,
	            "display": consentType ++ " Consent"
            }]
        }]
      }
    }
}

fun createImpiloPatient(resource) = createIdentifier("usual","http://lifehealthcare.impilo.patient", resource.id)
fun createImpiloEntityId(resource) = createIdentifier("usual","http://lifehealthcare.impilo.entity-id", resource.id)
fun createSouthAfricaId(resource, idsystem) = do {
    var idNumber = (resource.identifier filter ((i) -> (i.system == idsystem) or (i.'type'.coding[0].system == idsystem)or (i.'type'.coding[0].code == 'SAID'))) default []
    ---
    if(!isEmpty(idNumber))
        createIdentifier("usual","urn:country:identity:id", "urn:za:identity:" ++ idNumber[0].value)
    else
        {}
}

fun createIdentifier(use,system, resourceId) = {
	"use": use,
	"system": system,
	"value": resourceId
} 

fun managingOrganization(identifier, managingOrganization) = do {
var manOrg = if(!isEmpty(managingOrganization)) managingOrganization else {}
var merged = manOrg ++ {"managingOrganization": {
	(if(!manOrg."type"?) { "type": identifier.system } else {}),
	"reference": identifier.value 
 }} 
---
 (merged groupBy $$) mapObject (($$): ($ pluck $))
}

fun removeSpecialCharacters(pString) = pString replace /[^a-z0-9A-Z]/ with ""

fun batchJobItems(resourceType, total, blockSize, dateFrom, dateTo, location, queryParameters) = 0 to (total / blockSize) map (v) -> {
		resourceType: resourceType,
		pageCount: v,
		pageSize: blockSize,
		dates: {
			from: dateFrom,
			to: dateTo
		},
		callLocation: location,
		queryParameters: queryParameters
}
fun partOf(resource, system, value) = if(isWard(resource)) {
	"partOf": {
		"type": system,
		"reference": value
	} 
} else if(resource.partOf?) {
    "partOf" : resource.partOf
} else {}

fun isWard(resource) = resource.physicalType.coding[0].display == "Ward"

fun addCommunication(resource) = if(resource.communication?) (resource - "communication") ++ communication() else resource ++ communication()

fun communication() = {
	"communication": [
      {
        "language": {
          "coding": [
            {
              "display": "ENGLISH"
            }
          ]
        },
        "preferred": true
      }
    ]
}

fun buildConditions(fhirObj) = do {
var conditions = fhirObj.diagnosis filter ((item) -> item.condition.identifier.system == "https://lifehealthcare.impilo.icd-code-id")
---
    conditions map ((item) -> 
        { "resource":{
                "resourceType": "Condition",
            	"id": item.condition.identifier.value,
                "category": [
                    {
                    "coding": [
                        {
                        "system": "http://terminology.hl7.org/CodeSystem/condition-category",
                        "code": "encounter-diagnosis",
                        "display": "Encounter Diagnosis"
                        },
                        {
                        "system": "http://snomed.info/sct",
                        "code": "439401001",
                        "display": "Diagnosis"
                        }
                    ]
                    }
                ],
                "code": {
                    "coding": [
                    {
                        "system": item.extension[0].uri,
                        "code": item.extension[0].valueCodeableConcept.text,
                        "display": item.extension[0].valueCodeableConcept.coding[0].display
                    }
                    ],
                    "text": item.extension[0].valueCodeableConcept.coding[0].display
                },
                "subject": {
                    "reference": "urn:patient:impilo:" ++ fhirObj.subject.identifier.value
                },
                "encounter": {
                    "reference": "urn:encounter:global:" ++ fhirObj.id
                },
                "recordedDate": fhirObj.period.start
            }
        }
    )
}

fun buildProcedures(fhirObj) = do {
var procedures = fhirObj.diagnosis filter ((item) -> item.condition.identifier.system == "https://lifehealthcare.impilo.cpt-code-id")
var conditions = fhirObj.diagnosis filter ((item) -> item.condition.identifier.system == "https://lifehealthcare.impilo.icd-code-id")
---
    procedures map ((item) -> 
        {
            "resourceType": "Procedure",
            "id": item.condition.identifier.value,
            "status": fhirObj.status,
            "category": {
                "coding": [
                    {
                        "system": "http://snomed.info/sct",
                        "code": "CAT12342",
                        "display": "Diagnostic procedure (procedure)"
                    }
                ],
                "text": "Diagnostic procedure"
            },
            "code": {
                "coding": [
                    {
                        "system": item.extension[0].uri,
                        "code": item.extension[0].valueCodeableConcept.text,
                        "display": item.extension[0].valueCodeableConcept.coding[0].display
                    }
                ],
                "text": item.extension[0].valueCodeableConcept.coding[0].display
            },
            "subject": {
                "reference": "urn:patient:impilo:" ++ fhirObj.subject.identifier.value
            },
            "encounter": {
                "reference": "urn:encounter:global:" ++ fhirObj.id
            },
            "performedPeriod": {
                "start": fhirObj.period.start,
                "end": fhirObj.period.end
            },      
            "performer": fhirObj.participant map ((doctor) -> 
                {
                    "function": {
                        "coding": doctor."type".coding[0]
                    },
                    "actor": {
                        "reference": doctor.individual.reference
                    }
                }
            ),
            "location": fhirObj.location[0].location,
            "reasonCode": conditions map ((item) -> 
                {
                    "coding": [
                        {
                            "system": item.extension[0].uri,
                            "code": item.extension[0].valueCodeableConcept.text,
                            "display": item.extension[0].valueCodeableConcept.coding[0].display
                        }
                        ],
                        "text": item.extension[0].valueCodeableConcept.coding[0].display    
                }
            ),
            "reasonReference": conditions map ((item) -> 
                {
                    "reference": "urn:condition:global:" ++ item.condition.identifier.value
                }
            )
        }
    )
}