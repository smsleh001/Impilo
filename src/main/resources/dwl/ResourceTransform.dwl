fun transform(op : "Organization", resource) = resource
fun transform(op : "Location", resource) = resource
fun transform(op : "Practitioner", resource) = resource
fun transform(op : "PractitionerRole", resource) = resource
fun transform(op : "Patient", resource) = resource
fun transform(op : "RelatedPerson", resource) = resource
fun transform(op : "Encounter", resource) = resource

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
	((r - "resource")) ++ ("resource": {} ++ partOf(r.resource, "http://lifehealthcare.impilo.hospital-unit-id", hospitalUnitIdentifier.value )  ++ (((managingOrganization(hospitalUnitIdentifier,null))++ {"identifier": identifiers} ) ++ ((r.resource - "identifier" - "managingOrganization" - "partOf"))))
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

fun fix(op : "RelatedPerson", resources) = resources
fun fix(op : "Encounter", resources) = resources
fun fix(op : "Procedure", resources) = resources
fun fix(op : "Observation", resources) = resources
fun fix(op : "Condition", resources) = resources
fun fix(op : "QuestionnaireResponse", resources) = resources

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