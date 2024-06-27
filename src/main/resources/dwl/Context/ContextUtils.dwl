/**
 * Identifiers DataWeave library contains functions used for converting HealthCloud data into FHIR format.
 */

%dw 2.0
import * from dw::Runtime

fun globalIdentifier(resource) = do {
	var globalId = getGlobalIdentifier(resource)
	---
	{
		"use": "official",
		"system": "urn:custom:global:id",
		"value": "urn:" ++ lower(resource.resourceType) ++ ":global:" ++ globalId
	} 
}

fun matchIdentifiers(resource, locator) = resource.identifier filter ((i) -> i.'type'.coding[0].system == locator or i.system == locator or i."type".text == locator)

fun getGlobalIdentifier(resource) = do {
    var resourceType = resource.resourceType
	var identifierConfig = Mule::p('emr.resource.' ++ resourceType ++ '.globalIdentifier')
    var identifiers = identifierConfig splitBy (',')
    var identiferObjects = (flatten(identifiers map (v,i) ->  (
        if(upper(v) == 'ID')
            [{"value": resource.id}]
        else
  			matchIdentifiers(resource, v)
    )))
	---
    if(isEmpty(identiferObjects))
        resource.id
    else identiferObjects[0].value
}

fun buildLinkIdentifier(system, resource, value) = {
	"use": "official",
	"system": "urn:custom:sourcesystem:fhrid",
	"value": "urn:" ++ system ++ ":" ++ resource ++ ":" ++ value
} 

/**
 * This function takes the system and value of 
 * a source EHR and constructs a unique FHIR complaint identifier
 * @param system is system for which this identifier is being constructed
 * @param payload is the FHIR resource payload for which this identifier is being constructed
 * @return An FIHR complaint Identifier element.
 */
fun buildLinkIdentifier(system,payload) = buildLinkIdentifier(system, payload.resourceType, payload.id)
/**
 * This function takes the system and value of 
 * a source EHR and adds a unique FHIR complaint identifier
 * @param system is system for which this identifier is being constructed
 * @param payload is the FHIR resource payload for which this identifier is being constructed
 * @return An FIHR complaint Identifier element.
 */
fun addLinkIdentifier(payload) = payload - "identifier" ++ ("identifier": payload.identifier filter ($.system != 'urn:custom:sourcesystem:fhirid')) 

/**
 * This function takes the system and value of 
 * a source EHR and adds a unique FHIR complaint identifier
 * @param system is system for which this identifier is being constructed
 * @param payload is the FHIR resource payload for which this identifier is being constructed
 * @param identifier is the internalId of the destination resource
 * @return An FIHR complaint Identifier element.
 */


fun changeResourceContext(payload, removeIdentifiersList, identifiersList, id) = { "identifier": doIdentifiers(removeIdentifiersList,payload)} ++ (payload - "identifier")
//fun changeResourceContext(payload, removeIdentifiersList, identifiersList, id) = { "id": id } ++ { "identifier": doIdentifiers(removeIdentifiersList,payload)} ++ replaceManagingOrganization(identifiersList,replacePartOf(identifiersList,payload.partOf)) ++ (payload - "partOf" - "managingOrganization" - "identifier" - "id")

fun changeResourceContext(payload) = changeResourceContext(payload, [], [], "")

fun getSystem(identifier) = if(!isEmpty(identifier.system))
    identifier.system
else if(!isEmpty(identifier.'type'.coding[0].system))
    identifier.'type'.coding[0].system
else
    identifier."type".text

fun doIdentifiers(removeList, payload) = do {
	var sourceSystemName = Mule::p('emr.sourceSystem')
    ---
    flatten(([] ++	
    	if (payload.resourceType == "Organization" or payload.resourceType == "Location" or payload.resourceType == "Coverage")
    		[]
    	else 
    		[
    			globalIdentifier(payload),
	            {
	                "use": "usual",
	                "system": "urn:custom:sourcesystem:fhirid",
	                "value": "urn:" ++ lower(payload.resourceType default "") ++ ":" ++ lower(sourceSystemName) ++ ":" ++ payload.id
	            }
	        ]
        
    ) << ((payload.identifier filter ((ident) -> !isEmpty(getSystem(ident))) default []) distinctBy ((item, index) -> getSystem(item) ++ item.value)))
}

fun replacePartOf(identifiersList, partOfBody) = do {
    var matchItem = identifiersList[?($.source.identifier == partOfBody."type" and $.source.value == partOfBody.reference)][0]   
    ---
    {
        "partOf": {
            "reference": matchItem.destination.identifier,
            "type": matchItem.destination.system
        }
    }
}

fun partOf(resource, system, value) = if(isWard(resource)) {
	"partOf": {
		"type": system,
		"reference": value
	} 
} else if(resource.partOf?) {
    "partOf" : resource.partOf
} else {}

fun replaceManagingOrganization(identifiersList, payload) = do {
	if(payload.managingOrganization != null)(
		(payload - "managingOrganization") ++ buildManaginOrganization(identifiersList, payload)
	) else (
		payload
	)
} 

fun buildManaginOrganization(identifiersList, payload) = do {
    var matchItem = identifiersList[?($.source.identifier == payload.managingOrganization."system")][0]   
    ---
    {
	    "managingOrganization": {
	        "identifier": {
	            "use": "usual",
	              "system": "urn:custom:sourcesystem:fhirid",
	            "value": "urn:organization" ++ ":" ++ lower(Mule::p('emr.sourceSystem')) ++ ":" ++ matchItem.destination.identifier
	        },
	        "display": "Organization"
	    },
    }
}

fun isWard(resource) = resource.physicalType.coding[0].display == "Ward"