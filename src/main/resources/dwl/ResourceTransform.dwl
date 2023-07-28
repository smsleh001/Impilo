fun transform(op : "Organization", resource) = resource
fun transform(op : "Location", resource) = do {
var cleanIdentifiers = resource.identifier filter (c,v) -> (c.system == 'http://lifehealthcare.impilo.hospital-unit-id')
---
(resource - "identifier") ++ ("identifier": cleanIdentifiers) 
}
fun transform(op : "Practitioner", resource) = resource
fun transform(op : "Patient", resource) = resource
fun transform(op : "RelatedPerson", resource) = resource
fun transform(op : "Encounter", resource) = resource

fun fix(op : "Organization", resources) = resources

fun fix(op : "Location", resources) = resources map (r) -> do {
	var hospitalUnitIdentifier = (r.resource.identifier filter (f) -> f.system == "http://lifehealthcare.impilo.hospital-unit-id")[0] 
	var identifiers = (r.resource.identifier filter (f) -> f.system != "http://lifehealthcare.impilo.hospital-unit-id") default []
	---
	((r - "resource")) ++ ("resource": {} ++ (((managingOrganization(hospitalUnitIdentifier))++ {"identifier": identifiers} ) ++ ((r.resource - "identifier"))))
}

fun fix(op : "Practitioner", resources) = resources

fun fix(op : "Patient", resources) = resources map (r) -> do {
    var zaId = createSouthAfricaId(r.resource, "http://lifehealthcare.impilo.south-african-id")
    var identifiers = if(!isEmpty(zaId)) (r.resource.identifier default []) << zaId else (r.resource.identifier default [])
---
	(r - "resource") ++ {"resource": 
	({"identifier": (identifiers << createImpiloPatient(r.resource))<<createImpiloEntityId(r.resource) } 
		++ (r.resource - "identifier"))}
}

fun fix(op : "RelatedPerson", resources) = resources

fun fix(op : "Encounter", resources) = resources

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

fun managingOrganization(identifier) = {"managingOrganization": {
	"type": identifier.system,
	"reference": identifier.value 
}}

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
