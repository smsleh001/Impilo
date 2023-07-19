fun getIdentifierSystem(identifier) = if(!isEmpty(identifier.system)) 
    identifier.system 
else if(!isEmpty(identifier.'type'.coding[0].system))
    identifier.'type'.coding[0].system
else if(!isEmpty(identifier.'type'.text))
    identifier.'type'.text
else
    ""

fun validateIdentifier(identifier) = do {
var sys = getIdentifierSystem(identifier)
---
if(sys == "http://lifehealthcare.impilo.south-african-id") 
    sizeOf(identifier.value) == 13 and identifier.value != "0000000000000"
else if(isEmpty(sys)) 
    false
else
    true
}

fun removeInvalidIdentifiers(resource) = {"identifier": resource.identifier filter ((i) -> validateIdentifier(i))} ++ (resource - "identifier")
    
fun hasRequired(resourceType, resource) = do {
    var required = requiredList(resourceType)
    var matches = (resource.identifier filter ((i) -> (required contains i.system) or (required contains i.'type'.coding[0].system) or (required contains i.'type'.text))) default []
    ---
    if((required contains "id") and !isEmpty(resource.id))
        true
    else
    	!isEmpty(matches)
}

fun requiredList(resourceType) = Mule::p('emr.resource.' ++ resourceType ++ ".globalIdentifier") splitBy (",")
fun removeResourcesWithInvalidIdentifiers(resourceType,resources) = ((resources map (r) -> removeInvalidIdentifiers(r.resource)) default []) filter ((c) -> hasRequired(resourceType,c))

