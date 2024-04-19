        
fun filterResources(op : "Organization", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Location", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Practitioner", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "PractitionerRole", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Patient", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "RelatedPerson", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Encounter", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Observation", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Procedure", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Condition", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Consent", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "InsurancePlan", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources
fun filterResources(op : "Coverage", resources,parameters) = if(!isEmpty(resources) or !isEmpty(parameters)) filterPayload(op,resources,parameters) else resources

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


fun buildQueryParameters(resourceType, parameters) = do {
    var resource = (parameters.select filter (r) -> r.resource == resourceType)[0]
    ---
//    (resource.parameters filter ((param) -> !isEmpty(param.basedOn))
//    	map (v) -> v.parameter ++ "=" ++ v.value
//    ) joinBy "&"
	(resource.parameters 
    	map (v) -> v.parameter ++ "=" ++ (flatten([] << v.value) joinBy ",") 
    ) joinBy "&"
}

fun filterList(uniqueFields, resourceSelect) =  uniqueFields map (v) -> {"name": v, "filters": (resourceSelect.filters filter (k) -> k.element == v) map (f) -> { "operator": f.operator, "value": f.value }}

fun filterPayload(resourceType, payload, parameters) = do {
    var resource = (parameters.select filter (r) -> r.resource == resourceType)[0]
    var uniqueFields = resource.filters.element distinctBy $
    var fList = filterList(uniqueFields, resource)
    ---
    payload filter (res) -> evaluateFilters(res, fList)

}

fun evaluateFilters(resourceEntry, resourceFilter) = !((resourceFilter map (v) -> evaluateElement(resourceEntry, v.name, v.filters)) contains false)


fun evaluateElement(resourceEntry, elementName, elementFilters) = do {
    var elementValue = resourceEntry.resource[elementName]
    ---
    !((elementFilters map (e) -> compare(elementValue,e)) contains false)
}
 
fun compare(value, filter) = operatorExpression(value, filter.operator, filter.value)

fun operatorExpression(value1, operator, value2) = 
    if(operator == 'eq')
        (value1 == value2)
    else if(operator == 'ne')
        (value1 != value2)
    else if(operator == 'gt')
        (value1 > value2)
    else if(operator == 'lt')
        (value1 < value2)
    else  if(operator == 'ge')
        (value1 >= value2)
    else if(operator == 'le')
        (value1 <= value2)
    else if(operator == 'in')
        (value1 == value2)
    else if(operator == 'ni')
        (value1 == value2)
    else if(operator == 'empty')
        (isEmpty(value1))
    else if(operator == 'notEmpty')
        (!isEmpty(value1))
    else
        false
