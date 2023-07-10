%dw 2.0
import * from dw::Runtime

fun addResourceReference(locationReferences, payload, identifier) = locationReferences ++ buildResourceReference(payload, identifier)

fun addResourceReference(locationReferences, reference) = locationReferences ++ [reference]

fun buildResourceReference(payload, identifier) = do {
    var resourceIdentifier = (payload.identifier[?($.system == identifier)][0].value) default payload.id
    ---
    [{
	  "source": {
	    "system": identifier,
	    "identifier": identifier,
	    "resourceType": payload.resourceType,
	    "value": resourceIdentifier
	  },
	  "destination": {
	    "system": "urn:custom:sourcesystem:fhirid",
	    "resourceType": payload.resourceType,
	    "identifier": if(!(resourceIdentifier contains ("urn:" ++ lower(payload.resourceType))))
	    		("urn:" ++ lower(payload.resourceType) ++ ":" ++ Mule::p('emr.sourceSystem') ++ ":" ++ resourceIdentifier) 
	    	else
	    		(resourceIdentifier) 
	  }
	}]
}