/**
 * A library with needed dataweave utility functions.
 */

%dw 2.0
import * from dw::core::Strings
/**
 * Cleans the provided object of blank strings, null values,
 * empty objects, and empty arrays.
 * @param obj is an Object to clean.
 * @return A cleaned object.
 */
fun clean(obj:Object) = (
    removeNull(
        obj mapObject (value, key, index) -> (
            if (typeOf(value) as String == "Array")
                (key): clean(value)
            else if (typeOf(value) as String == "Object")
                (key): clean(value)
            else if (!isEmpty(value) and value != "")
                (key): value
            else (key): null
        )
    )
)

fun wrapBundleEntries(entries) = {
    "resourceType": "Bundle",
    "type": "collection",
    "total": sizeOf(entries),
    entry: entries
}

/**
 * Cleans the provided array of blank strings, null values,
 * empty objects, and empty arrays.
 * @param arr is an Array to clean.
 * @return A cleaned Array.
 */
fun clean(arr:Array) = (
    removeNull(
        arr map (value, index) -> (
            if (typeOf(value) as String == "Array")
                clean(value)
            else if (typeOf(value) as String == "Object")
                clean(value)
            else if (!isEmpty(value) and value != "")
                value
            else null
        )
    )
)

/**
 * Removes all null items from an array.
 * @param arr is an array.
 * @return An array with null items removed.
 */
fun removeNull(arr:Array) = (
    if (!isEmpty(arr))
        arr filter ($ != null and !isEmpty($))
    else []
)

/**
 * Removes all null values from an object.
 * @param obj is an object.
 * @return An object with null values removed.
 */
fun removeNull(obj:Object) = (
    if (!isEmpty(obj))
        obj mapObject (value, key, index) -> 
        (
            (key): value
        ) if (!isEmpty(value))
    else {}
)

/**
 * Converts the input value based on the mapping in the config file.
 * @param fieldName is the string name to use in the mapping
 * @param fieldValue is the value to map against
 * @param defaultValue is the default value for when the 
 *        value does not exist in the map
 * @return A mapped value as String
 */
fun getMappedValue(fieldName, fieldValue, defaultValue) = 
	if (!isEmpty(fieldValue))
		Mule::p(("mappings." ++ fieldName ++ "." ++ fieldValue)) default defaultValue 
	else defaultValue
	as String
	
/**
 * Concatenates the provided inputs to a full name 
 * @param tile is the persons title.
 * @param firstName is the persons name.
 * @param lastName is the persons surname.
 * @return A full name.
 */
fun getFullName(title, firstName, lastName) = 
	(if (!isEmpty(title))
        title ++ " "
    else "")
    ++
    (if (!isEmpty(firstName))
        firstName ++ " "
    else "")
    ++
    (if (!isEmpty(lastName))
        lastName ++ " "
    else "")
    as String

/**
 * Formats the input value based on the mapping in the config file.
 * @param fieldName is the string name to use in the mapping
 * @param fieldValue is the value to format
 * @return A formatted date
 */
fun formatDate(fieldName, fieldValue) = 
    if (!isEmpty(fieldValue)) 
    	fieldValue as Date 
            {format: Mule::p("formats." ++ fieldName  ++ ".sourceFormat")} as Date
			{format: Mule::p("formats." ++ fieldName  ++ ".destinationFormat")}
	else null

/**
 * Builds the patient reference from the given input
 * @param idNo the South African identity number
 * @param passportNo passport number
 * @param countryName country of passport
 * @return A formatted reference string
 */	
fun getPatientReference(idNo, passportNo, countryName, dateOfBirth) =
	if (!isEmpty(idNo))
		"urn:za:identity:" ++ removeSpecialCharacters(idNo)
	else if (!isEmpty(passportNo))
		"urn:" ++ getMappedValue("country", countryName, "undefined") ++ ":passport:" ++ removeSpecialCharacters(passportNo) ++ "_" ++ dateOfBirth as Date {format: 'yyyy/MM/dd'} as String {format: "yyyy-MM-dd"}
	else null
	
/**
 * Retrieves the patient identity source from the given input
 * @param idNo the South African identity number
 * @param passportNo passport number
 * @return The source system identifier
 */	
fun getPatientIdentitySource(idNo, passportNo) =
	if (!isEmpty(idNo))
		"urn:country:identity:id"
	else if (!isEmpty(passportNo))
		"urn:country:passport:id"
	else null
	
fun removeSpecialCharacters(pString) = 
	upper(pString replace /[^a-z0-9A-Z]/ with "")
	
fun removeSpaces(pString) = 
	upper(pString replace " " with "")