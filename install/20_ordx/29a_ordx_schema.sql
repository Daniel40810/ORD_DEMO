-- ===========================================================================
-- ORD_DEMO - Stufe 7a / 29a: XML-Schema fuer comments (urn:ordx:medium:1)
--
-- Registriert das Schema der Analyse als XML, die ORDX seit 3c in comments
-- (ORDAudio, ORDVideo, ORDDoc) und in KA_ROH schreibt: Namensraum
-- urn:ordx:medium:1, Wurzel medium (Plan Stufe 7, Entscheidung 7).
-- Global, Eigentuemer ORDX, binaer - so prueft die Datenbank beim Einfuegen
-- in eine gebundene Spalte voll (Nachlauf zum Inventar, B1). Die Schema-URL
-- ist eine http-Adresse, weil XML DB eine urn:-Adresse als Datei oeffnen will
-- (ORA-31154, LPX-00202); der Namensraum bleibt urn:ordx:medium:1.
--
-- Ist das Schema schon registriert, bleibt es (eine Spalte, die daran
-- gebunden ist, haengt sonst in der Luft); das Skript laesst sich also
-- wiederholen. deinstall.sql entfernt es.
-- Aufruf aus install.sql und stufe7a_aktualisieren.sql als SYS.
-- ===========================================================================

PROMPT
PROMPT === 29a ORDX: XML-Schema urn:ordx:medium:1 ===
DECLARE
  c_url CONSTANT VARCHAR2(100) := 'http://xmlns.ordx.local/medium-1.xsd';
  c_xsd CONSTANT VARCHAR2(32767) := q'~<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" targetNamespace="urn:ordx:medium:1"
           xmlns="urn:ordx:medium:1" elementFormDefault="qualified">
  <xs:simpleType name="stufeTyp">
    <xs:restriction base="xs:string">
      <xs:enumeration value="OK"/>
      <xs:enumeration value="WARNUNG"/>
      <xs:enumeration value="FEHLER"/>
    </xs:restriction>
  </xs:simpleType>
  <xs:complexType name="eigenschaftTyp">
    <xs:simpleContent>
      <xs:extension base="xs:string">
        <xs:attribute name="name" type="xs:string" use="required"/>
      </xs:extension>
    </xs:simpleContent>
  </xs:complexType>
  <xs:complexType name="feldTyp">
    <xs:simpleContent>
      <xs:extension base="xs:string">
        <xs:attribute name="id" type="xs:string" use="required"/>
        <xs:attribute name="name" type="xs:string"/>
      </xs:extension>
    </xs:simpleContent>
  </xs:complexType>
  <xs:complexType name="befundTyp">
    <xs:simpleContent>
      <xs:extension base="xs:string">
        <xs:attribute name="code" use="required">
          <xs:simpleType>
            <xs:restriction base="xs:string">
              <xs:pattern value="ORDX-[0-9]{4}"/>
            </xs:restriction>
          </xs:simpleType>
        </xs:attribute>
        <xs:attribute name="stufe" type="stufeTyp" use="required"/>
      </xs:extension>
    </xs:simpleContent>
  </xs:complexType>
  <xs:element name="medium">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="art" type="xs:string" minOccurs="0"/>
        <xs:element name="format" type="xs:string" minOccurs="0"/>
        <xs:element name="mime" type="xs:string" minOccurs="0"/>
        <xs:element name="bytes" type="xs:nonNegativeInteger" minOccurs="0"/>
        <xs:element name="endung" type="xs:string" minOccurs="0"/>
        <xs:element name="erkannt" type="xs:string" minOccurs="0"/>
        <xs:element name="eigenschaften" minOccurs="0">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="eigenschaft" type="eigenschaftTyp" minOccurs="0" maxOccurs="unbounded"/>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
        <xs:element name="metadaten" minOccurs="0" maxOccurs="unbounded">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="feld" type="feldTyp" minOccurs="0" maxOccurs="unbounded"/>
            </xs:sequence>
            <xs:attribute name="quelle" type="xs:string" use="required"/>
            <xs:attribute name="zeichensatz" type="xs:string"/>
          </xs:complexType>
        </xs:element>
        <xs:element name="befunde" minOccurs="0">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="befund" type="befundTyp" minOccurs="0" maxOccurs="unbounded"/>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
      </xs:sequence>
      <xs:attribute name="ordx" type="xs:string" use="required"/>
      <xs:attribute name="status" type="stufeTyp" use="required"/>
    </xs:complexType>
  </xs:element>
</xs:schema>~';
  l_anzahl PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_anzahl FROM dba_xml_schemas WHERE schema_url = c_url;
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ' || c_url || ' ist schon registriert - bleibt');
  ELSE
    DBMS_XMLSCHEMA.registerSchema(schemaurl => c_url,
                                  schemadoc => XMLTYPE(c_xsd),
                                  local     => FALSE,
                                  gentypes  => FALSE,
                                  gentables => FALSE,
                                  owner     => 'ORDX',
                                  options   => DBMS_XMLSCHEMA.REGISTER_BINARYXML);
    DBMS_OUTPUT.PUT_LINE('  ' || c_url || ' registriert (global, Eigentuemer ORDX, binaer)');
  END IF;
END;
/
COLUMN eigner     FORMAT A8
COLUMN schema_url FORMAT A40
COLUMN binaer     FORMAT A6
SELECT owner AS eigner, schema_url, binary AS binaer, local AS lokal
  FROM dba_xml_schemas
 WHERE schema_url = 'http://xmlns.ordx.local/medium-1.xsd';
