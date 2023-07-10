/**
 * Organization Location DataWeave library contains functions used for converting HealthCloud data into FHIR format.
 */

%dw 2.0
import * from dw::Runtime

fun locationFromOrganization (payload) = do {
	var sourceSystem = Mule::p('emr.sourceSystem')
	---
	{
	    "resourceType": "Location",
	    "identifier": [
	        {
	            "use": "usual",
	            "system": "urn:custom:sourcesystem:fhirid",
	            "value": "urn:location" ++ ":" ++ lower(sourceSystem) ++ ":" ++ (payload.id default "undefined")
	        }
	    ],
	    
	    "operationalStatus": {
	        "code": "Premises",
	        "userSelected": false
	    },
	    "name": payload.name ++ " (Location)",
	    "alias": payload.alias,
	    "description": payload.name ++ " (Location)",
	    "address": payload.address[?($."type" == "physical")][0],
	    "physicalType": {
	        "coding": [
	            {
	                "system": "http://lifehealthcare.impilo.hospital-unit-resource-type",
	                "code": "99",
	                "display": "Hospital",
	                "userSelected": false
	            }
	        ]
	    },
	    "managingOrganization": {
	        "identifier": {
	            "use": "usual",
	              "system": "urn:custom:sourcesystem:fhirid",
	            "value": "urn:organization" ++ ":" ++ lower(sourceSystem) ++ ":" ++ payload.id
	        },
	        "display": "Organization"
	    },
	    "extension": [
	        {
	            "uri": "http://lifehealthcare.impilo.service-category-id",
	            "valueCodeableConcept": {
	                "coding": [
	                    {
	                        "userSelected": false
	                    }
	                ]
	            }
	        },
	        {
	            "uri": "http://lifehealthcare.impilo.treatment-service-category-facet-id",
	            "valueCodeableConcept": {
	                "coding": [
	                    {
	                        "userSelected": false
	                    }
	                ]
	            }
	        }
	    ],
	}
}
