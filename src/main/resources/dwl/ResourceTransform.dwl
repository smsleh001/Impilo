import * from dw::core::Strings
import * from dwl::Util
import * from dw::util::Coercions

fun transform(op : "Organization", resource) = resource
fun transform(op : "Location", resource) = resource
fun transform(op : "Practitioner", resource) = resource
fun transform(op : "PractitionerRole", resource) = resource
fun transform(op : "Patient", resource) = resource
fun transform(op : "RelatedPerson", resource) = resource
fun transform(op : "Encounter", resource) = resource
fun transform(op : "Consent", resource) = resource
fun transform(op : "InsurancePlan", resource) = resource
fun transform(op : "Observation", resource) = resource
fun transform(op : "Coverage", resource) = resource

fun fix(op : "Organization", resources, parentObjectList) = resources map (r) -> do {
    var inType = r.resource."type"[0].text
    var resType = if (inType == "Administrator") "Administrator" else if (inType == "Payer") "Scheme" else inType
    var globalId = if ((inType == "Administrator") or (inType == "Payer"))
                "urn:" ++ lower(resType) ++ ":global:" ++ (r.resource.identifier filter ((item) -> item.system == "http://lifehealthcare.impilo.fund-id"))[0].value
             else "urn:organization:global:" ++ r.resource.id
    var iMedsSId = if (inType == "Healthcare Provider")
                "urn:organization:imedssid:" ++ upper((r.resource.identifier filter ((item) -> item.system == "http://lifehealthcare.impilo.imedssid"))[0].value)
             else null
    ---
    { "resource" :
        {
            "resourceType": "Organization",
            "active": r.resource.active,
            "type": [
            {
                "coding": [
                {
                    "system": "http://terminology.hl7.org/CodeSystem/organization-type",
                    "code": resType,
                    "display": resType
                }
                ],
                "text": resType
            }
            ],
            "name": r.resource.name
        }
        ++
        {
            "identifier" : [
                    {
                        "system": "urn:custom:global:id",
                        "value": globalId,
                        "use": "official"
                    },
                    {
			            "use": "usual",
			            "system": "urn:custom:sourcesystem:fhirid",
			            "value": "urn:organization:impilo:" ++ r.resource.id
			        },
                    if(!isEmpty(iMedsSId))
                    {
			            "use": "usual",
			            "system": "http://lifehealthcare.impilo.imedssid",
			            "value": iMedsSId
			        } 
                    else null 
                ]
        }
        ++
        (r.resource - "id" - "active" - "type" - "name" - "identifier" - "alias" - "meta" - "resourceType") //- "telecom" - "address" - "extension"
    }
}

fun fix(op : "Location", resources, parentObjectList) = resources map (r) -> do {
	var hospitalUnitIdentifier = (r.resource.identifier filter (f) -> f.system == "http://lifehealthcare.impilo.hospital-unit-id")[0] 
	var identifiers = (r.resource.identifier filter (f) -> f.system != "http://lifehealthcare.impilo.hospital-unit-id") default []
	---
	((r - "resource")) ++ ("resource": {} ++ partOf(r.resource, "http://lifehealthcare.impilo.hospital-unit-id", hospitalUnitIdentifier.value )  ++ (((managingOrganization(hospitalUnitIdentifier,isWard(r.resource)))
		++
        {
            "identifier" : [
                    {
                        "system": "urn:custom:global:id",
                        "value": "urn:location:global:" ++ r.resource.id,
                        "use": "official"
                    },
                    {
			            "use": "usual",
			            "system": "urn:custom:sourcesystem:fhirid",
			            "value": "urn:location:impilo:" ++ r.resource.id
			        }
                ]
        }
	) ++ ((r.resource - "identifier" - "managingOrganization" - "partOf" - "id"))))
}

fun fix(op : "Practitioner", resources, parentObjectList) = resources map (r) -> (r - "resource") 
++ 
(({"resource": ((addCommunication(r.resource)) - "address")
	++ 
    { "address":
        r.resource.address map ((addr) -> 
            addr
            ++
            {
                "text": (addr.city ++ " " ++ addr.district ++ " " ++ addr.state ++ " " ++ addr.postalCode ++ " " ++ addr.country) replace "\n" with ""
            }
        )
    }
}))

fun fix(op : "Patient", resources, parentObjectList) = flatten(resources map (r) -> do {
    var zaId = createSouthAfricaId(r.resource, "http://lifehealthcare.impilo.south-african-id")
    var passport = createPassport(r.resource, "http://lifehealthcare.impilo.passport")
    var fixedIdentifiers = fixIdentifiers(r.resource)
    var identifiers = if(!isEmpty(zaId)) (fixedIdentifiers default []) << zaId else if(!isEmpty(passport)) (fixedIdentifiers default []) << passport else (fixedIdentifiers default [])
---
    [(r - "resource") ++ {"resource": 
	({"identifier": (identifiers << createImpiloPatient(r.resource))} 
		++ (addCommunication(r.resource) - "identifier")) - "extension"}]
	++
	buildPatientConsent(r.resource)
})

fun fix(op : "PractitionerRole", resources, parentObjectList) = flatten(resources map (r) -> do {
	var orgIdentifierValue = (r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-governing-body-identity")[0].value default ""
    var orgRef = ("http://lifehealthcare.impilo.practice-identifier/" ++ (r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-identifier").value[0]) default ""
	---
    [({
    	"resource": {
            "resourceType": "Organization",
            "id": orgIdentifierValue,
		    "identifier": 
		    	( (r.resource.identifier filter (f) -> f."type".coding[0].system ==  "http://lifehealthcare.impilo.practice-identifier")
		    	  <<  	
			      {
			        "use": "official",
			        "system": "urn:custom:global:id",
			        "value": "urn:organization:global:" ++ orgIdentifierValue
			      }
			    ),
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
    (r.resource - "identifier" - "organization" - "period")
    ++
    {
        "period": {
            "start": r.resource.period.start,
            "end": if(r.resource.period.end?) (if((now() + |P99Y|) < r.resource.period.end) (now() + |P99Y|) else r.resource.period.end) else null 
        }
    }
    ++
    {
        "organization": {
            "reference": orgRef,
            "identifier": {
                    "system": "urn:custom:global:id",
                    "value": "urn:organization:global:"   ++ orgIdentifierValue
                },
            "display": (if(!isEmpty(r.resource.text))
		    		    	r.resource.text
		    	    	else "Practice Nr. - " ++ orgIdentifierValue)
        }
    }
    )
    ]
})

fun fix(op : "Encounter", resources, parentObjectList) = flatten(resources map (r) -> (
    [{
    "resource":
        r.resource - "class"  - "subject" - "participant" - "identifier" - "diagnosis" - "status" - "location"
        // Status
        ++ {
        	"status": capitalize(r.resource.status) replace "-" with " "
        }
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
            "participant": (r.resource.participant filter (!((Mule::p(("filters.Encounter.participant") default "Member,Guarantor") contains $."type"[0].text))) map ((participant) ->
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
            ))
        }
        // serviceProvider from LAST location
        ++
        (if (!isEmpty((r.resource.location[0].physicalType.coding default [] filter ((coding) -> coding.display == "Hospital"))[0].code))
        {
            "serviceProvider": {
                "reference": "urn:organization:imedssid:" ++ (r.resource.location[0].physicalType.coding default [] filter ((coding) -> coding.display == "Hospital"))[0].code,
                "type": "http://lifehealthcare.impilo.imedssid"
            }
        }
        else {"serviceProvider" : null})
        ++ 
        // location fixes
        (if (r.resource.location?)
        { "location": 
            r.resource.location map ((l) -> 
                { "location": {
                        "reference": "urn:location:global:" ++ l.location.reference default "",
                        "type": l.location."type"
                    }   
                }
                ++
                l - "location"
            )
        }
        else {"location" : null})
    }]
    // Add conditions
    ++ buildConditions(r.resource)
    // Add procedures
    ++ buildProcedures(r.resource)
))

fun fix(op : "RelatedPerson", resources, parentObjectList) = flatten(resources map (r) -> do {
    var patientRef = "urn:patient:impilo:" ++ r.resource.patient.identifier.value
	---
	r.resource.relationship map ((relationShip) -> 
        if (!isEmpty(relationShip.text))
	        { "resource" : 
	            r.resource - "patient" - "relationship" - "id"
	            ++
	            {
	                "id": r.resource.id ++ relationShip.text,
	                "patient": {
	                    "reference": patientRef
	                },
	                "relationship": {
	                    "coding": [
	                        {
	                        "code": relationShip.text ++ "-Patient",
	                        "userSelected": false
	                        }
	                    ],
	                    "text": relationShip.text ++ "-Patient"
	                }
	            }
	        }
	    else null
    )
}) filter ((item, index) -> item !=null)

fun fix(op : "Procedure", resources, parentObjectList) = resources

fun fix(op : "Observation", resources, parentObjectList) = resources map (r) -> do {
    var encounterRef = "urn:encounter:global:" ++ substringAfterLast(r.resource.encounter.reference, "/")
    var patientRef = (parentObjectList filter ((item) -> item.Encounter == encounterRef))[0].Patient default ""
    ---
    { "resource" : 
    	r.resource - "encounter" - "valueCodeableConcept" - "performer"
    	++ 
    	{
	        "encounter": {
                "reference": encounterRef
            },
            "subject": {
	            "reference": patientRef
            }
        }
        ++
        if(!r.resource.valueString? and r.resource.valueInteger?){
            "valueString": toString(r.resource.valueInteger)
        } else {}
    }
}

fun fix(op : "Condition", resources, parentObjectList) = resources
fun fix(op : "QuestionnaireResponse", resources, parentObjectList) = resources

fun fix(op : "Consent", resources, parentObjectList) = resources map (r) -> do {
    var consentType = upper(substring(r.resource.category[0].coding[0].code, 0, 3))
    var status = if(r.resource.status == "active") "Signed" else "Rejected" 
    ---
    { "resource" : {
        "resourceType" : "Consent",
        "id": r.resource.patient.identifier.value ++ consentType,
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

fun fix(op : "InsurancePlan", resources, parentObjectList) = flatten(resources map (r) -> do {
    [{"resource":
    ((r.resource - "ownedBy" - "administeredBy")) ++
        { 
            "ownedBy": {
                "reference": "urn:organization:impilo:" ++ r.resource.ownedBy.reference,
                "type": "urn:custom:sourcesystem:fhirid"
            },
            "administeredBy": {
                "reference": "urn:organization:impilo:" ++ r.resource.administeredBy.reference,
                "type": "urn:custom:sourcesystem:fhirid"
            }
        }
    }]
    <<
	{
      "resource":
        {
        "resourceType": "OrganizationAffiliation",
        "id": (r.resource.administeredBy.reference ++ r.resource.ownedBy.reference) replace  "_" with "",
        "active": true,
        "organization": {
            "reference": "urn:organization:impilo:" ++ r.resource.ownedBy.reference,
            "type": "urn:custom:sourcesystem:fhirid"
        },
        "participatingOrganization": {
            "reference": "urn:organization:impilo:" ++ r.resource.administeredBy.reference,
            "type": "urn:custom:sourcesystem:fhirid"
        },
        "code": [
            {
            "coding": [
                {
                "system": "SFDC/HealthCloudGA__ReciprocalRole__c",
                "code": getMappedValue("organizationAffiliation", "role", "undefined")
                }
            ]
            }
        ]
        }
    }
})

fun fix(op : "Coverage", resources, parentObjectList) = resources map (r) -> do {
    var policyHolderID = (r.resource.policyHolder.extension filter ((item) -> item.uri == "http://lifehealthcare.impilo.coverage.member.south-african-id"))[0].valueIdentifier.value
    var policyHolderDob = (r.resource.policyHolder.extension filter ((item) -> item.uri == "http://lifehealthcare.impilo.member.member.date-of-birth"))[0].valueDate
    var planId = (r.resource.extension filter ((item) -> item.valueIdentifier.system == "http://lifehealthcare.impilo.option-id"))[0].valueIdentifier.value
    ---
    {
        "resource":
        {
            "resourceType": "Coverage",
            "id": r.resource.id,
            "subscriberID": r.resource.subscriberID,
            "beneficiary": r.resource.beneficiary.identifier.value,
            "resourceId": r.resource.id,
            "membershipNumber": r.resource.subscriberID,
            "policyHolder": {
                    "reference": getPatientReference(policyHolderID, null, null, policyHolderDob)
            },
            "payor": [
                {   "reference" : "urn:organization:impilo:" ++ r.resource.payor[0].identifier.value,
                    "display": r.resource.payor[0].display
                }
            ],
            "identifier": [
                {
	                    "system": "urn:custom:global:id",
	                    "value": "urn:coverage:global:",
	                    "use": "official"
	            },
                {
	                    "system": "urn:custom:sourcesystem:fhirid",
	                    "value": "urn:coverage:impilo:" ++ r.resource.id,
	                    "use": "usual"
	            },
                {
                    "system": "MembershipNumber",
                    "value": r.resource.subscriberID
                }
            ],
            "status": r.resource.status,
            "beneficiary": {
                "reference": "urn:patient:impilo:" ++ r.resource.beneficiary.identifier.value
            },
            "dependent": r.resource.dependant
        }
        ++
        if (!isEmpty(planId)){
	         "class": [
	         	               {
	                    "type": {
	                        "coding": [
	                            {
	                                "system": "http://lifehealthcare.impilo.option-id",
	                                "code": "Option Id"
	                            }
	                        ]
	                    },
	                    "value": "urn:insuranceplan:global:" ++ planId
	                }
	            ]
	       } else {}
    }
}

fun createImpiloPatient(resource) = createIdentifier("usual","http://lifehealthcare.impilo.patient", resource.id)

fun createSouthAfricaId(resource, idsystem) = do {
    var idNumber = (resource.identifier filter ((i) -> (i.system == idsystem) or (i.'type'.coding[0].system == idsystem)or (i.'type'.coding[0].code == 'SAID'))) default []
    ---
    if(!isEmpty(idNumber))
        createIdentifier("usual","urn:country:identity:id", "urn:za:identity:" ++ idNumber[0].value)
    else
        {}
}

fun createPassport(resource, idsystem) = do {
    var idNumber = (resource.identifier filter ((i) -> (i.system == idsystem) or (i.'type'.coding[0].system == idsystem)or (i.'type'.coding[0].code == 'PPN'))) default []
    ---
    if(!isEmpty(idNumber))
        createIdentifier("usual","urn:country:passport:id", "urn:undefined:passport:" ++ idNumber[0].value ++ "_" ++ resource.birthDate)
    else
        {}
}

fun fixIdentifiers(resource) = resource.identifier map ((i) -> 
    if(i.'type'.coding[0].system == "http://lifehealthcare.impilo.passport")
        i - "value" ++ {"value": i.value ++ "_" ++ resource.birthDate}
    else 
        i
)

fun createIdentifier(use,system, resourceId) = {
	"use": use,
	"system": system,
	"value": resourceId
} 

fun managingOrganization(identifier, isWard) = do {
var id = "h." ++ identifier.value
var merged = {"managingOrganization": {
	"type": "urn:custom:global:id",
	"reference": "urn:organization:global:" ++ id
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
		"type": "urn:custom:global:id",
		"reference": "urn:organization:global:h." ++ value
	} 
} else if(resource.partOf?) {
    "partOf": {
		"type": "urn:custom:global:id",
		"reference": "urn:location:global:" ++ resource.partOf.reference
	}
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
                "category": [{
                    	"coding": conditions filter ((c) -> c.condition.display == item.condition.display) map ((i) ->  
                        	{
                        		"system": "http://terminology.hl7.org/CodeSystem/condition-category",
                        		"code": i.use.text replace /\s/ with "_",
                        		"display": i.use.text
                        	}
                        )
                }],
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
    ) distinctBy $..code 
}

fun buildProcedures(fhirObj) = do {
var procedures = fhirObj.diagnosis filter ((item) -> item.condition.identifier.system == "https://lifehealthcare.impilo.cpt-code-id")
var conditions = fhirObj.diagnosis filter ((item) -> item.condition.identifier.system == "https://lifehealthcare.impilo.icd-code-id")
---
    procedures map ((item) -> 
        { "resource":{
	            "resourceType": "Procedure",
	            "id": item.condition.identifier.value,
	            "status": capitalize(fhirObj.status),
                "category": {
                    	"coding": procedures filter ((p) -> p.condition.display == item.condition.display) map ((i) ->  
                        	{
                        		"system": "http://terminology.hl7.org/CodeSystem/procedure-category",
                        		"code": i.use.text replace /\s/ with "_",
                        		"display": i.use.text
                        	}
                        )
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
	            "performer": (fhirObj.participant filter (!("Member,Guarantor" contains $."type"[0].text))) 
                map ((participant) ->
                    {
                        "function": {
                            "coding": [
                                {
                                    "code": participant."type"[0].coding[0].code,
                                    "display": participant."type"[0].text,
                                    "system": "http://lifehealthcare.impilo.encounter-participant-type"
                                }
                            ],
                            "text": participant."type"[0].text
                        },
                        "actor": {
                            "reference": "urn:practitioner:impilo:" ++ participant.individual.identifier.value
                        }
                    }
                ),
	            "location": fhirObj.location[0].location,
	            
	            // The codes has duplicates and there are even duplicate conditions
	            // Should be a unique list
	            // Salesforce only has one bundle lookup
	            // Investigate the value in creating a bundle for each procedure
	            // Impilo does not link procedures to conditions
//	            "reasonCode": conditions map ((item) -> 
//	                {
//	                    "coding": [
//	                        {
//	                            "system": item.extension[0].uri,
//	                            "code": item.extension[0].valueCodeableConcept.text,
//	                            "display": item.extension[0].valueCodeableConcept.coding[0].display
//	                        }
//	                        ],
//	                        "text": item.extension[0].valueCodeableConcept.coding[0].display    
//	                }
//	            ),
//	            "reasonReference": conditions map ((item) -> 
//	                {
//	                    "reference": "urn:condition:global:" ++ item.condition.identifier.value
//	                }
//	            )
	        }
        }
    ) distinctBy $..code
}

fun buildPatientConsent(fhirObj) = if(fhirObj.extension?) fhirObj.extension map (r) -> do {
    var consentType =   if ((r.uri) contains("receive-marketing"))
                            "Marketing"
                        else if ((r.uri) contains("receive-reminders"))
                            "Reminders"
                        else "Other"
    var status = if(r.valueBinary == true) "Signed" else "Rejected" 
    ---
        { "resource" :  {
            "resourceType" : "Consent",
            "id": fhirObj.id ++ consentType,
            "identifier": [
		      {
		        "use": "official",
		        "system": "urn:custom:global:id",
		        "value": "urn:consent:global:" ++ fhirObj.id ++ consentType
		      }
		    ],
            "status" : status,
            "subject": {
                    "reference": "urn:patient:impilo:" ++ fhirObj.id,
                    "display": fhirObj.name[0].text
                },
            "date" : fhirObj.meta.lastUpdated,
            "regulatoryBasis" : [{
                "coding" : [{
                    "system" : "urn:consent:global:code",
                    "code" : "urn:consent:global:" ++ consentType,
                    "display": consentType ++ " Consent"
                }]
            }]
        }}
} else {}


fun coverageUpdate(entryBundle, coverageIds) = entryBundle map(item) -> do  {
	var identifier = (coverageIds filter ((idListItem) -> idListItem contains item.beneficiary))[0]
	---
	
	{
		(
			if(!isEmpty(item.subscriberID) and !isEmpty(identifier)){
						"identifier":[
			        {
				        "system": "urn:custom:global:id",
				        "value": "urn:coverage:global:" ++ item.subscriberID ++ "_" ++ substring(((identifier[?((substring($,0,19)) == "urn:patient:global:")])[0]),19,1000),
				        "use": "official"
				    },
			        {
			            "system": "urn:custom:sourcesystem:fhirid",
			            "value": "urn:coverage:impilo:" ++ item.resourceId,
			            "use": "usual"
			        },
			        {
			            "system": "MembershipNumber",
			            "value": item.membershipNumber
			        }
			    ]
			}else {}
				
		),
	    "resourceType": item.resourceType,
	    "id": item.id,
	    (
	        if(!isEmpty(item.policyHolder))
	            "policyHolder": item.policyHolder
	        else
	            {}
	    ),
	    (
	        if(!isEmpty(item.payor))
	            "payor": item.payor
	        else
	            {}
	    ),
	    "status": item.status,
	    "beneficiary": item.beneficiary,
	    (
	        if(!isEmpty(item.class))
	            "class": item.class
	        else
	            {}
	    )
	}
}