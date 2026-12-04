/**
 * perl-libxml-sax.c
 * $Id$
 *
 * This is free software, you may use it and distribute it under the same terms as
 * Perl itself.
 *
 * Copyright 2001-2003 AxKit.com Ltd., 2002-2006 Christian Glahn, 2006-2009 Petr Pajas
*/

#ifdef __cplusplus
extern "C" {
#endif
/* Disable this and use a threaded perl to test MSVC compilation errors */
#define PERL_NO_GET_CONTEXT     /* we want efficiency */

#include "EXTERN.h"
#include "perl.h"
#include "XSUB.h"
#include "ppport.h"

#include <stdlib.h>
#include <stdint.h>
#include <libxml/xmlmemory.h>
#include <libxml/parser.h>
#include <libxml/parserInternals.h>
#include <libxml/tree.h>
#include <libxml/entities.h>
#include <libxml/xmlerror.h>

#include "perl-libxml-sax.h"

#ifdef __cplusplus
}
#endif


/*
   we must call CLEAR_SERROR_HANDLER upon each excurse from
   perl
*/
#define WITH_SERRORS

#ifdef WITH_SERRORS
#define CLEAR_SERROR_HANDLER /*xmlSetStructuredErrorFunc(NULL,NULL);*/
#else
#define CLEAR_SERROR_HANDLER
#endif

#define NSDELIM ':'
/* #define NSDEFAULTURI "http://www.w3.org/XML/1998/namespace" */
#define NSDEFAULTURI "http://www.w3.org/2000/xmlns/"
/* Per-element namespace declaration frame for SAX2 end_prefix_mapping */
typedef struct _PmmNsBinding PmmNsBinding;
struct _PmmNsBinding {
    xmlChar *prefix;
    xmlChar *uri;
};

typedef struct _PmmNsFrame PmmNsFrame;
struct _PmmNsFrame {
    PmmNsFrame *parent;
    int nb_namespaces;
    PmmNsBinding *bindings; /* owned copies */
};

typedef struct {
    SV * parser;
    PmmNsFrame *ns_frames;
    HV * locator;
    SV * handler;
    SV * saved_error;
    struct CBuffer *charbuf;
    int joinchars;
} PmmSAXVector;

typedef PmmSAXVector* PmmSAXVectorPtr;

struct CBufferChunk {
	struct CBufferChunk *next;
	xmlChar *data;
	size_t len;
};

struct CBuffer {
	struct CBufferChunk *head;
	struct CBufferChunk *tail;
};

static U32 PrefixHash; /* pre-computed */
static U32 NsURIHash;
static U32 NameHash;
static U32 LocalNameHash;
static U32 AttributesHash;
static U32 ValueHash;
static U32 DataHash;
static U32 TargetHash;
static U32 VersionHash;
static U32 EncodingHash;
static U32 PublicIdHash;
static U32 SystemIdHash;

/* helper function C2Sv is ment to work faster than the perl-libxml-mm
   version. this shortcut is useful, because SAX handles only UTF8
   strings, so there is no conversion logic required.
*/
SV*
_C2Sv( const xmlChar *string, const xmlChar *dummy )
{

    dTHX;
    SV *retval = &PL_sv_undef;
    STRLEN len;

    if ( string != NULL ) {
        len = xmlStrlen( string );
        retval = NEWSV(0, len+1);
        sv_setpvn(retval, (const char *)string, len );
#ifdef HAVE_UTF8
        SvUTF8_on( retval );
#endif
    }

    return retval;
}

SV*
_C2Sv_len( const xmlChar *string, STRLEN len )
{

    dTHX;
    SV *retval = &PL_sv_undef;

    if ( string != NULL ) {
        retval = NEWSV(0, len+1);
        sv_setpvn(retval, (const char *)string, (STRLEN) len );
#ifdef HAVE_UTF8
        SvUTF8_on( retval );
#endif
    }

    return retval;
}

void
PmmSAXInitialize(pTHX)
{
    PERL_HASH(PrefixHash,     "Prefix",        6);
    PERL_HASH(NsURIHash,      "NamespaceURI", 12);
    PERL_HASH(NameHash,       "Name",          4);
    PERL_HASH(LocalNameHash,  "LocalName",     9);
    PERL_HASH(AttributesHash, "Attributes",   10);
    PERL_HASH(ValueHash,      "Value",         5);
    PERL_HASH(DataHash,       "Data",          4);
    PERL_HASH(TargetHash,     "Target",        6);
    PERL_HASH(VersionHash,    "Version",       7);
    PERL_HASH(EncodingHash,   "Encoding",      8);
    PERL_HASH(PublicIdHash,   "PublicId",      8);
    PERL_HASH(SystemIdHash,   "SystemId",      8);
}

xmlSAXHandlerPtr PSaxGetHandler();
void PSaxCharactersFlush(void *, struct CBuffer *);


/* Character buffering functions */

struct CBufferChunk * CBufferChunkNew(void) {
	struct CBufferChunk *newchunk = xmlMalloc(sizeof(struct CBufferChunk));
	dTHX;

	if (newchunk == NULL) {
		croak("Out of memory in SAX character buffering");
	}

	memset(newchunk, 0, sizeof(struct CBufferChunk));
	return newchunk;
}

struct CBuffer * CBufferNew(void) {
	struct CBuffer *new = xmlMalloc(sizeof(struct CBuffer));
	struct CBufferChunk *newchunk;
	dTHX;

	if (new == NULL) {
		croak("Out of memory in SAX character buffering");
	}

	newchunk = CBufferChunkNew();
	memset(new, 0, sizeof(struct CBuffer));

	new->head = newchunk;
	new->tail = newchunk;

	return new;
}

void CBufferPurge(struct CBuffer *buffer) {
	struct CBufferChunk *p1;
	struct CBufferChunk *p2;

	if (buffer == NULL || buffer->head == NULL || buffer->head->data == NULL) {
		return;
	}

	if ((p1 = buffer->head)) {

		while(p1) {
			p2 = p1->next;

			if (p1->data) {
				xmlFree(p1->data);
			}

			xmlFree(p1);

			p1 = p2;
		}
	}

	buffer->head = CBufferChunkNew();
	buffer->tail = buffer->head;
}

void CBufferFree(struct CBuffer *buffer) {
	struct CBufferChunk *p1;
	struct CBufferChunk *p2;

	if (buffer == NULL) {
		return;
	}

	if ((p1 = buffer->head)) {

		while(p1) {
			p2 = p1->next;

			if (p1->data) {
				xmlFree(p1->data);
			}

			xmlFree(p1);

			p1 = p2;
		}
	}

	xmlFree(buffer);

	return;
}

size_t CBufferLength(struct CBuffer *buffer) {
	size_t length = 0;
	struct CBufferChunk *cur;

	for(cur = buffer->head; cur; cur = cur->next) {
		if (length > SIZE_MAX - cur->len) {
			croak("XML::LibXML: SAX character buffer overflow");
		}
		length += cur->len;
	}

	return length;
}

void CBufferAppend(struct CBuffer *buffer, const xmlChar *newstring, size_t len) {
	xmlChar *copy = xmlMalloc(len);
	dTHX;

	if (copy == NULL) {
		croak("Out of memory in SAX character buffering");
	}

	memcpy(copy, newstring, len);

	buffer->tail->data = copy;
	buffer->tail->len = len;
	buffer->tail->next = CBufferChunkNew();
	buffer->tail = buffer->tail->next;
}

xmlChar * CBufferCharacters(struct CBuffer *buffer) {
	size_t length = CBufferLength(buffer);
	xmlChar *new = xmlMalloc(length + 1);
	xmlChar *p = new;
	size_t copied = 0;
	struct CBufferChunk *cur;

    /* We need this because stderr on some perls requires
     * my_perl. See:
     *
     * https://rt.cpan.org/Public/Bug/Display.html?id=69082
     *
     * */
	dTHX;

	if (new == NULL) {
		croak("Out of memory in SAX character buffering");
	}

	if (buffer->head == NULL || buffer->head->data == NULL) {
		return NULL;
	}

	for(cur = buffer->head;cur;cur = cur->next) {
		if (! cur->data) {
			continue;
		}

		if ((copied = copied + cur->len) > length) {
			fprintf(stderr, "string overflow\n");
			abort();
		}

		memcpy(p, cur->data, cur->len);
		p += cur->len;
	}

	new[length] = '\0';

	return new;
}

/* end character buffering functions */


/* Namespace frame helpers for SAX2 */

static void
PmmNsFramePush(PmmSAXVectorPtr sax, int nb_namespaces,
               const xmlChar **namespaces)
{
    PmmNsFrame *frame;
    int i;

    frame = (PmmNsFrame *)xmlMalloc(sizeof(PmmNsFrame));
    if (frame == NULL)
    {
        return;
    }
    frame->parent = sax->ns_frames;
    frame->nb_namespaces = nb_namespaces;
    if (nb_namespaces > 0)
    {
        frame->bindings = (PmmNsBinding *)xmlMalloc(nb_namespaces * sizeof(PmmNsBinding));
        if (frame->bindings == NULL)
        {
            xmlFree(frame);
            return;
        }
        for (i = 0; i < nb_namespaces; i++)
        {
            frame->bindings[i].prefix = namespaces[2 * i]
                                        ? xmlStrdup(namespaces[2 * i])
                                        : NULL;
            frame->bindings[i].uri    = namespaces[2 * i + 1]
                                        ? xmlStrdup(namespaces[2 * i + 1])
                                        : NULL;
        }
    }
    else
    {
        frame->bindings = NULL;
    }
    sax->ns_frames = frame;
}

static void
PmmNsFramePop(PmmSAXVectorPtr sax)
{
    PmmNsFrame *frame = sax->ns_frames;
    PmmNsFrame *parent;
    int i;

    if (frame == NULL)
    {
        return;
    }
    parent = frame->parent;
    for (i = 0; i < frame->nb_namespaces; i++)
    {
        if (frame->bindings[i].prefix)
        {
            xmlFree(frame->bindings[i].prefix);
        }
        if (frame->bindings[i].uri)
        {
            xmlFree(frame->bindings[i].uri);
        }
    }
    if (frame->bindings)
    {
        xmlFree(frame->bindings);
    }
    xmlFree(frame);
    sax->ns_frames = parent;
}

static void
PmmNsFrameFreeAll(PmmSAXVectorPtr sax)
{
    while (sax->ns_frames)
    {
        PmmNsFramePop(sax);
    }
}


void
PmmSAXInitContext( xmlParserCtxtPtr ctxt, SV * parser, SV * saved_error )
{
    PmmSAXVectorPtr vec = NULL;
    SV ** th;
    SV ** joinchars;

    dTHX;

    CLEAR_SERROR_HANDLER
    vec = (PmmSAXVector*) xmlMalloc( sizeof(PmmSAXVector) );
    if ( vec == NULL )
    {
        croak("Out of memory in PmmSAXInitContext");
    }

    vec->ns_frames = NULL;

    vec->locator = NULL;

    vec->saved_error = saved_error;

    vec->parser  = SvREFCNT_inc( parser );
    th = hv_fetch( (HV*)SvRV(parser), "HANDLER", 7, 0 );
    if ( th != NULL && SvTRUE(*th) ) {
        vec->handler = SvREFCNT_inc(*th)  ;
    }
    else {
        vec->handler = NULL;
    }

    joinchars = hv_fetch((HV*)SvRV(parser), "JOIN_CHARACTERS", 15, 0);

    if (joinchars != NULL) {
    	vec->joinchars = (SvIV(*joinchars));
    } else {
    	vec->joinchars = 0;
    }

    if (vec->joinchars) {
        vec->charbuf = CBufferNew();
    } else {
    	vec->charbuf = NULL;
    }

    if ( ctxt->sax ) {
        xmlFree( ctxt->sax );
    }
    ctxt->sax = PSaxGetHandler();

    ctxt->_private = (void*)vec;
}

void
PmmSAXCloseContext( xmlParserCtxtPtr ctxt )
{
    PmmSAXVector * vec = (PmmSAXVectorPtr) ctxt->_private;
    dTHX;

    if ( vec->handler != NULL ) {
        SvREFCNT_dec( vec->handler );
        vec->handler = NULL;
    }

    CBufferFree(vec->charbuf);
    vec->charbuf = NULL;

    xmlFree( ctxt->sax );
    ctxt->sax = NULL;

    SvREFCNT_dec( vec->parser );
    vec->parser = NULL;

    PmmNsFrameFreeAll( vec );
    vec->ns_frames = NULL;

    if ( vec->locator != NULL ) {
        SvREFCNT_dec( vec->locator );
        vec->locator = NULL;
    }

    xmlFree( vec );
    ctxt->_private = NULL;
}


static void
PSaxStartPrefix( PmmSAXVectorPtr sax, const xmlChar * prefix,
                 const xmlChar * uri, SV * handler )
{
    dTHX;
    HV * param;
    SV * rv;

    dSP;

    ENTER;
    SAVETMPS;

    param = newHV();

    (void) hv_store(param, "NamespaceURI", 12,
             _C2Sv(uri, NULL), NsURIHash);

    if ( prefix != NULL ) {
        (void) hv_store(param, "Prefix", 6,
                 _C2Sv(prefix, NULL), PrefixHash);
    }
    else {
        (void) hv_store(param, "Prefix", 6,
                 _C2Sv((const xmlChar*)"", NULL), PrefixHash);
    }

    PUSHMARK(SP) ;
    XPUSHs(handler);

    rv = newRV_noinc((SV*)param);

    XPUSHs(rv);
    PUTBACK;

    call_method( "start_prefix_mapping", G_SCALAR | G_EVAL | G_DISCARD );
    sv_2mortal(rv);
    if (SvTRUE(ERRSV)) {
        croak_obj;
    }
    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

static void
PSaxEndPrefix( PmmSAXVectorPtr sax, const xmlChar * prefix,
               const xmlChar * uri, SV * handler )
{
    dTHX;
    HV * param;
    SV * rv;

    dSP;

    ENTER;
    SAVETMPS;
    param = newHV();
    (void) hv_store(param, "NamespaceURI", 12,
             _C2Sv(uri, NULL), NsURIHash);

    if ( prefix != NULL ) {
        (void) hv_store(param, "Prefix", 6,
                 _C2Sv(prefix, NULL), PrefixHash);
    }
    else {
        (void) hv_store(param, "Prefix", 6,
                 _C2Sv((const xmlChar *)"", NULL), PrefixHash);
    }

    PUSHMARK(SP) ;
    XPUSHs(handler);


    rv = newRV_noinc((SV*)param);

    XPUSHs(rv);
    PUTBACK;

    call_method( "end_prefix_mapping", G_SCALAR | G_EVAL | G_DISCARD );
    sv_2mortal(rv);
    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

#define XML_STR_NOT_EMPTY(s) ((s)[0] != 0)

static xmlChar *
PmmGenNsName( const xmlChar * name, const xmlChar * nsURI )
{
    int namelen = 0;
    int urilen = 0;
    xmlChar * retval = NULL;

    if ( name == NULL ) {
        return NULL;
    }
    namelen = xmlStrlen( name );

    retval = xmlStrncat( retval, (const xmlChar *)"{", 1 );
    if ( nsURI != NULL ) {
        urilen = xmlStrlen( nsURI );
        retval = xmlStrncat( retval, nsURI, urilen );
    }
    retval = xmlStrncat( retval, (const xmlChar *)"}", 1 );
    retval = xmlStrncat( retval, name, namelen );
    return retval;
}

static xmlChar *
PmmBuildQName( const xmlChar * prefix, const xmlChar * localname )
{
    xmlChar * qname;
    int plen;
    int llen;

    if ( prefix != NULL && prefix[0] != 0 ) {
        plen = xmlStrlen(prefix);
        llen = xmlStrlen(localname);
        qname = (xmlChar *)xmlMalloc(plen + 1 + llen + 1);
        if (qname == NULL) {
            return NULL;
        }
        memcpy(qname, prefix, plen);
        qname[plen] = ':';
        memcpy(qname + plen + 1, localname, llen + 1);
    }
    else {
        qname = xmlStrdup(localname);
    }
    return qname;
}

HV *
PmmGenCharDataSV( pTHX_ PmmSAXVectorPtr sax, const xmlChar * data, int len )
{
    HV * retval = newHV();

    if ( data != NULL && XML_STR_NOT_EMPTY( data ) ) {
        (void) hv_store(retval, "Data", 4,
                 _C2Sv_len(data, len), DataHash);
    }

    return retval;
}

HV *
PmmGenPISV( pTHX_ PmmSAXVectorPtr sax,
            const xmlChar * target,
            const xmlChar * data )
{
    HV * retval = newHV();

    if ( target != NULL && XML_STR_NOT_EMPTY( target ) ) {
        (void) hv_store(retval, "Target", 6,
                 _C2Sv(target, NULL), TargetHash);

        if ( data != NULL && XML_STR_NOT_EMPTY( data ) ) {
            (void) hv_store(retval, "Data", 4,
                     _C2Sv(data, NULL), DataHash);
        }
        else {
            (void) hv_store(retval, "Data", 4,
                     _C2Sv((const xmlChar *)"", NULL), DataHash);
        }
    }

    return retval;
}

HV *
PmmGenDTDSV( pTHX_ PmmSAXVectorPtr sax,
	     const xmlChar * name,
	     const xmlChar * publicId,
	     const xmlChar * systemId )
{
    HV * retval = newHV();
    if ( name != NULL && XML_STR_NOT_EMPTY( name ) ) {
      (void) hv_store(retval, "Name", 4,
	       _C2Sv(name, NULL), NameHash);
    }
    if ( publicId != NULL && XML_STR_NOT_EMPTY( publicId ) ) {
      (void) hv_store(retval, "PublicId", 8,
	       _C2Sv(publicId, NULL), PublicIdHash);
    }
    if ( systemId != NULL && XML_STR_NOT_EMPTY( systemId ) ) {
      (void) hv_store(retval, "SystemId", 8,
	       _C2Sv(systemId, NULL), SystemIdHash);
    }
    return retval;
}

HV *
PmmGenLocator( xmlSAXLocatorPtr loc)
{
    dTHX;
    HV * locator = newHV();

    const xmlChar * PublicId = loc->getPublicId(NULL);
    const xmlChar * SystemId = loc->getSystemId(NULL);

    if ( PublicId != NULL && XML_STR_NOT_EMPTY( PublicId ) ) {
      (void) hv_store(locator, "PublicId", 8,
           newSVpv((char *)PublicId, 0), 0);
    }

    if ( SystemId != NULL && XML_STR_NOT_EMPTY( SystemId ) ) {
      (void) hv_store(locator, "SystemId", 8,
           newSVpv((char *)SystemId, 0), 0);
    }

    return locator;
}


void
PmmUpdateLocator( xmlParserCtxtPtr ctxt )
{
    dTHX;
    const xmlChar * encoding;
    const xmlChar * version;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;

    if (sax->locator == NULL) {
        return;
    }

    (void) hv_store(sax->locator, "LineNumber", 10,
         newSViv(ctxt->input->line), 0);

    (void) hv_store(sax->locator, "ColumnNumber", 12,
         newSViv(ctxt->input->col), 0);

    encoding = ctxt->input->encoding;
    version = ctxt->input->version;

    if ( encoding != NULL && XML_STR_NOT_EMPTY( encoding ) ) {
      (void) hv_store(sax->locator, "Encoding", 8,
           newSVpv((char *)encoding, 0), 0);
    }

    if ( version != NULL && XML_STR_NOT_EMPTY( version ) ) {
      (void) hv_store(sax->locator, "XMLVersion", 10,
           newSVpv((char *)version, 0), 0);
    }
}

void
PSaxSetDocumentLocator(void *ctx, xmlSAXLocatorPtr loc)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr  sax  = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    SV * handler          = sax->handler;
    SV * rv;

    dSP;

    if (sax->joinchars)
    {
        PSaxCharactersFlush(ctxt, sax->charbuf);
    }

    ENTER;
    SAVETMPS;

    PUSHMARK(SP) ;

    XPUSHs(handler);

    sax->locator = PmmGenLocator(loc);

    rv = newRV_inc((SV*)sax->locator);
    XPUSHs( rv);

    PUTBACK;

    call_method( "set_document_locator", G_SCALAR | G_EVAL | G_DISCARD );
    sv_2mortal(rv) ;

    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

void
PSaxStartDocument(void * ctx)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax   = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    HV* empty;
    SV * handler         = sax->handler;

    SV * rv;
    if ( handler != NULL ) {

        dSP;
        PmmUpdateLocator(ctx);

        ENTER;
        SAVETMPS;

        empty = newHV();
        PUSHMARK(SP) ;
        XPUSHs(handler);
        XPUSHs(sv_2mortal(newRV_noinc((SV*)empty)));
        PUTBACK;

        call_method( "start_document", G_SCALAR | G_EVAL | G_DISCARD );
        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        SPAGAIN;

        PUSHMARK(SP) ;


        XPUSHs(handler);

        empty = newHV();
        if ( ctxt->version != NULL ) {
            (void) hv_store(empty, "Version", 7,
                     _C2Sv(ctxt->version, NULL), VersionHash);
        }
        else {
            (void) hv_store(empty, "Version", 7,
                     _C2Sv((const xmlChar *)"1.0", NULL), VersionHash);
        }

        if ( ctxt->input->encoding != NULL ) {
            (void) hv_store(empty, "Encoding", 8,
                     _C2Sv(ctxt->input->encoding, NULL), EncodingHash);
        }

        rv = newRV_noinc((SV*)empty);
        XPUSHs( rv);

        PUTBACK;

        call_method( "xml_decl", G_SCALAR | G_EVAL | G_DISCARD );
	CLEAR_SERROR_HANDLER
        sv_2mortal(rv);
        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        FREETMPS ;
        LEAVE ;
    }
    CLEAR_SERROR_HANDLER
}

void
PSaxEndDocument(void * ctx)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr  sax  = (PmmSAXVectorPtr)ctxt->_private;

    dTHX;
    dSP;

    PmmUpdateLocator(ctx);

    if (sax->joinchars)
    {
        PSaxCharactersFlush(ctxt, sax->charbuf);
    }


    ENTER;
    SAVETMPS;

    PUSHMARK(SP) ;
    XPUSHs(sax->parser);
    PUTBACK;

    call_pv( "XML::LibXML::_SAXParser::end_document", G_SCALAR | G_EVAL | G_DISCARD );
    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

static void
PSaxStartElementNs(void *ctx,
                   const xmlChar *localname,
                   const xmlChar *prefix,
                   const xmlChar *URI,
                   int nb_namespaces,
                   const xmlChar **namespaces,
                   int nb_attributes,
                   int nb_defaulted,
                   const xmlChar **attributes)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr  sax  = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    HV * element;
    HV * attrhash;
    SV * handler = sax->handler;
    SV * rv;
    SV * arv;
    xmlChar * qname;
    int i;

    dSP;

    PmmUpdateLocator(ctx);

    if (sax->joinchars)
    {
        PSaxCharactersFlush(ctxt, sax->charbuf);
    }

    ENTER;
    SAVETMPS;

    PmmNsFramePush(sax, nb_namespaces, namespaces);

    for (i = 0; i < nb_namespaces; i++)
    {
        const xmlChar *ns_prefix = namespaces[i * 2];
        const xmlChar *ns_uri    = namespaces[i * 2 + 1];
        if ( !xmlStrEqual(ns_prefix, (const xmlChar *)"xml") )
        {
            PSaxStartPrefix(sax, ns_prefix, ns_uri, handler);
        }
    }

    element = newHV();
    qname = PmmBuildQName(prefix, localname);

    (void) hv_store(element, "Name", 4,
             _C2Sv(qname, NULL), NameHash);
    (void) hv_store(element, "LocalName", 9,
             _C2Sv(localname, NULL), LocalNameHash);
    (void) hv_store(element, "NamespaceURI", 12,
             _C2Sv(URI != NULL ? URI : (const xmlChar *)"", NULL),
             NsURIHash);
    (void) hv_store(element, "Prefix", 6,
             _C2Sv(prefix != NULL ? prefix : (const xmlChar *)"", NULL),
             PrefixHash);

    if (qname != NULL)
    {
        xmlFree(qname);
    }

    attrhash = newHV();

    for (i = 0; i < nb_attributes; i++)
    {
        const xmlChar *a_local = attributes[i * 5];
        const xmlChar *a_prefix = attributes[i * 5 + 1];
        const xmlChar *a_uri   = attributes[i * 5 + 2];
        const xmlChar *a_val   = attributes[i * 5 + 3];
        const xmlChar *a_end   = attributes[i * 5 + 4];
        STRLEN a_vlen          = (STRLEN)(a_end - a_val);
        HV * atV;
        xmlChar *a_qname;
        xmlChar *keyname;
        int keylen;
        U32 keyhash = 0;

        atV = newHV();
        a_qname = PmmBuildQName(a_prefix, a_local);

        (void) hv_store(atV, "Name", 4,
                 _C2Sv(a_qname, NULL), NameHash);
        (void) hv_store(atV, "LocalName", 9,
                 _C2Sv(a_local, NULL), LocalNameHash);
        (void) hv_store(atV, "Value", 5,
                 _C2Sv_len(a_val, a_vlen), ValueHash);
        (void) hv_store(atV, "NamespaceURI", 12,
                 _C2Sv(a_uri != NULL ? a_uri : (const xmlChar *)"", NULL),
                 NsURIHash);
        (void) hv_store(atV, "Prefix", 6,
                 _C2Sv(a_prefix != NULL ? a_prefix : (const xmlChar *)"", NULL),
                 PrefixHash);

        keyname = PmmGenNsName(a_local, a_uri);
        keylen = xmlStrlen(keyname);
        PERL_HASH(keyhash, (const char *)keyname, keylen);
        (void) hv_store(attrhash, (const char *)keyname, keylen,
                 newRV_noinc((SV*)atV), keyhash);
        xmlFree(keyname);

        if (a_qname != NULL)
        {
            xmlFree(a_qname);
        }
    }

    for (i = 0; i < nb_namespaces; i++)
    {
        const xmlChar *ns_prefix = namespaces[i * 2];
        const xmlChar *ns_uri    = namespaces[i * 2 + 1];
        HV * atV;
        xmlChar *keyname;
        int keylen;
        U32 keyhash = 0;

        atV = newHV();

        if (ns_prefix != NULL && ns_prefix[0] != 0)
        {
            xmlChar *attr_name;
            int plen = xmlStrlen(ns_prefix);

            attr_name = (xmlChar *)xmlMalloc(6 + plen + 1);
            if (attr_name != NULL)
            {
                memcpy(attr_name, "xmlns:", 6);
                memcpy(attr_name + 6, ns_prefix, plen + 1);
                (void) hv_store(atV, "Name", 4,
                         _C2Sv(attr_name, NULL), NameHash);
                xmlFree(attr_name);
            }

            (void) hv_store(atV, "Prefix", 6,
                     _C2Sv((const xmlChar *)"xmlns", NULL), PrefixHash);
            (void) hv_store(atV, "LocalName", 9,
                     _C2Sv(ns_prefix, NULL), LocalNameHash);
            (void) hv_store(atV, "NamespaceURI", 12,
                     _C2Sv((const xmlChar *)NSDEFAULTURI, NULL), NsURIHash);

            keyname = PmmGenNsName(ns_prefix,
                                   (const xmlChar *)NSDEFAULTURI);
        }
        else
        {
            (void) hv_store(atV, "Name", 4,
                     _C2Sv((const xmlChar *)"xmlns", NULL), NameHash);
            (void) hv_store(atV, "Prefix", 6,
                     _C2Sv((const xmlChar *)"", NULL), PrefixHash);
            (void) hv_store(atV, "LocalName", 9,
                     _C2Sv((const xmlChar *)"xmlns", NULL), LocalNameHash);
            (void) hv_store(atV, "NamespaceURI", 12,
                     _C2Sv((const xmlChar *)"", NULL), NsURIHash);

            keyname = PmmGenNsName((const xmlChar *)"xmlns", NULL);
        }

        (void) hv_store(atV, "Value", 5,
                 _C2Sv(ns_uri != NULL ? ns_uri : (const xmlChar *)"", NULL),
                 ValueHash);

        keylen = xmlStrlen(keyname);
        PERL_HASH(keyhash, (const char *)keyname, keylen);
        (void) hv_store(attrhash, (const char *)keyname, keylen,
                 newRV_noinc((SV*)atV), keyhash);
        xmlFree(keyname);
    }

    arv = newRV_noinc((SV*)attrhash);
    (void) hv_store(element, "Attributes", 10, arv, AttributesHash);

    PUSHMARK(SP) ;
    XPUSHs(handler);
    rv = newRV_noinc((SV*)element);
    XPUSHs(rv);
    PUTBACK;

    call_method( "start_element", G_SCALAR | G_EVAL | G_DISCARD );
    sv_2mortal(rv) ;

    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

static void
PSaxEndElementNs(void *ctx,
                 const xmlChar *localname,
                 const xmlChar *prefix,
                 const xmlChar *URI)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr  sax  = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    SV * handler = sax->handler;
    SV * rv;
    HV * element;
    xmlChar * qname;

    dSP;

    PmmUpdateLocator(ctx);

    if (sax->joinchars)
    {
        PSaxCharactersFlush(ctxt, sax->charbuf);
    }

    ENTER;
    SAVETMPS;

    element = newHV();
    qname = PmmBuildQName(prefix, localname);

    (void) hv_store(element, "Name", 4,
             _C2Sv(qname, NULL), NameHash);
    (void) hv_store(element, "LocalName", 9,
             _C2Sv(localname, NULL), LocalNameHash);
    (void) hv_store(element, "NamespaceURI", 12,
             _C2Sv(URI != NULL ? URI : (const xmlChar *)"", NULL),
             NsURIHash);
    (void) hv_store(element, "Prefix", 6,
             _C2Sv(prefix != NULL ? prefix : (const xmlChar *)"", NULL),
             PrefixHash);

    if (qname != NULL)
    {
        xmlFree(qname);
    }

    PUSHMARK(SP) ;
    XPUSHs(handler);
    rv = newRV_noinc((SV*)element);
    XPUSHs(rv);
    PUTBACK;

    call_method( "end_element", G_SCALAR | G_EVAL | G_DISCARD );
    sv_2mortal(rv);

    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;

    if (sax->ns_frames != NULL)
    {
        PmmNsFrame *frame = sax->ns_frames;
        int j;
        for (j = frame->nb_namespaces - 1; j >= 0; j--)
        {
            const xmlChar *ns_prefix = frame->bindings[j].prefix;
            const xmlChar *ns_uri    = frame->bindings[j].uri;
            if ( !xmlStrEqual(ns_prefix, (const xmlChar *)"xml") )
            {
                PSaxEndPrefix(sax, ns_prefix, ns_uri, handler);
            }
        }
        PmmNsFramePop(sax);
    }
    CLEAR_SERROR_HANDLER
}

void
PSaxCharactersDispatch(void *ctx, const xmlChar * ch, int len) {
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    HV* element;
    SV * handler;
    SV * rv = NULL;

    if ( sax == NULL ) {
/*         warn( "lost my sax context!? ( %s, %d )\n", ch, len ); */
        return;
    }

    handler = sax->handler;

    if ( ch != NULL && handler != NULL ) {

        dSP;

        ENTER;
        SAVETMPS;

        PUSHMARK(SP) ;

        XPUSHs(handler);
        element = PmmGenCharDataSV(aTHX_ sax, ch, len );

        rv = newRV_noinc((SV*)element);
        XPUSHs(rv);
        sv_2mortal(rv);

        PUTBACK;

        call_method( "characters", G_SCALAR | G_EVAL | G_DISCARD );

        if (SvTRUE(ERRSV)) {
            croak_obj;
        }
        FREETMPS ;
        LEAVE ;

    }
    CLEAR_SERROR_HANDLER;
}

void PSaxCharactersFlush (void *ctx, struct CBuffer *buffer) {
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;
    xmlChar *ch;
    size_t buflen;
    int len;

    if (buffer->head == NULL || buffer->head->data == NULL) {
        return;
    }

    ch = CBufferCharacters(sax->charbuf);
    buflen = CBufferLength(sax->charbuf);
    if (buflen > (size_t)INT_MAX) {
        xmlFree(ch);
        CBufferPurge(buffer);
        croak("XML::LibXML: SAX character data exceeds maximum length");
    }
    len = (int)buflen;

    CBufferPurge(buffer);

    PSaxCharactersDispatch(ctx, ch, len);
    xmlFree(ch);
}

void PSaxCharacters (void *ctx, const xmlChar * ch, int len) {
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;

    PmmUpdateLocator(ctx);

    if (sax->joinchars) {
        struct CBuffer *buffer = sax->charbuf;
        CBufferAppend(buffer, ch, len);
        return;
    }

    PSaxCharactersDispatch(ctx, ch, len);
}

void
PSaxComment(void *ctx, const xmlChar * ch) {
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    HV* element;
    SV * handler = sax->handler;
    SV * rv = NULL;

    PmmUpdateLocator(ctx);

    if ( ch != NULL && handler != NULL ) {
        dSP;

        int len = xmlStrlen( ch );

        if (sax->joinchars)
        {
            PSaxCharactersFlush(ctxt, sax->charbuf);
        }

        ENTER;
        SAVETMPS;

        PUSHMARK(SP) ;
        XPUSHs(handler);
        element = PmmGenCharDataSV(aTHX_ sax, ch, len);

        rv = newRV_noinc((SV*)element);
        XPUSHs(rv);
        PUTBACK;

        call_method( "comment", G_SCALAR | G_EVAL | G_DISCARD );
        sv_2mortal(rv);

        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        FREETMPS ;
        LEAVE ;
    }
    CLEAR_SERROR_HANDLER
}

void
PSaxCDATABlock(void *ctx, const xmlChar * ch, int len) {
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    HV* element;
    SV * handler = sax->handler;
    SV * rv = NULL;

    PmmUpdateLocator(ctx);

    if ( ch != NULL && handler != NULL ) {
        dSP;

        if (sax->joinchars)
        {
            PSaxCharactersFlush(ctxt, sax->charbuf);
        }


        ENTER;
        SAVETMPS;

        PUSHMARK(SP) ;
        XPUSHs(handler);
        PUTBACK;
        call_method( "start_cdata", G_SCALAR | G_EVAL | G_DISCARD );
        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        SPAGAIN;
        PUSHMARK(SP) ;

        XPUSHs(handler);
        element = PmmGenCharDataSV(aTHX_ sax, ch, len);

        rv = newRV_noinc((SV*)element);
        XPUSHs(rv);
        PUTBACK;

        call_method( "characters", G_SCALAR | G_EVAL | G_DISCARD);
        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        SPAGAIN;
        PUSHMARK(SP) ;

        XPUSHs(handler);
        PUTBACK;

        call_method( "end_cdata", G_SCALAR | G_EVAL | G_DISCARD );
        sv_2mortal(rv);

        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        FREETMPS ;
        LEAVE ;

    }
    CLEAR_SERROR_HANDLER

}

void
PSaxProcessingInstruction( void * ctx, const xmlChar * target, const xmlChar * data )
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax   = (PmmSAXVectorPtr)ctxt->_private;
    dTHX;
    SV * handler          = sax->handler;
    SV * element;
    SV * rv = NULL;

    PmmUpdateLocator(ctx);

    if ( handler != NULL ) {
        dSP;

        if (sax->joinchars)
        {
            PSaxCharactersFlush(ctxt, sax->charbuf);
        }

        ENTER;
        SAVETMPS;

        PUSHMARK(SP) ;
        XPUSHs(handler);
        element = (SV*)PmmGenPISV(aTHX_ sax, (const xmlChar *)target, data);
        rv = newRV_noinc((SV*)element);
        XPUSHs(rv);

        PUTBACK;

        call_method( "processing_instruction", G_SCALAR | G_EVAL | G_DISCARD );

        sv_2mortal(rv);

        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        FREETMPS ;
        LEAVE ;
    }
    CLEAR_SERROR_HANDLER
}

void PSaxExternalSubset (void * ctx,
			const xmlChar * name,
			const xmlChar * ExternalID,
			const xmlChar * SystemID)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax   = (PmmSAXVectorPtr)ctxt->_private;

    dTHX;
    SV * handler          = sax->handler;
    SV * element;
    SV * rv = NULL;

    PmmUpdateLocator(ctx);

    if ( handler != NULL ) {
        dSP;

        ENTER;
        SAVETMPS;

        PUSHMARK(SP) ;
        XPUSHs(handler);
        element = (SV*)PmmGenDTDSV(aTHX_ sax,
				   name,
				   ExternalID,
				   SystemID);
        rv = newRV_noinc((SV*)element);
        XPUSHs(rv);

        PUTBACK;

        call_method( "start_dtd", G_SCALAR | G_EVAL | G_DISCARD );
        sv_2mortal(rv);

        if (SvTRUE(ERRSV)) {
            croak_obj;
        }

        PUSHMARK(SP) ;
        XPUSHs(handler);
        rv = newRV_noinc((SV*)newHV()); /* empty */
        XPUSHs(rv);

        PUTBACK;

        call_method( "end_dtd", G_SCALAR | G_EVAL | G_DISCARD );

        FREETMPS ;
        LEAVE ;
    }
    CLEAR_SERROR_HANDLER
    return;
}


/*

void PSaxInternalSubset (void * ctx,
			const xmlChar * name,
			const xmlChar * ExternalID,
			const xmlChar * SystemID)
{
  // called before ExternalSubset
  // if used, how do we generate the correct start_dtd ?
}

void PSaxElementDecl (void *ctx, const xmlChar *name,
		      int type,
		      xmlElementContentPtr content) {
  // this one is  not easy to implement
  // since libxml2 has no (reliable) public method
  // for dumping xmlElementContent :-(
}

void
PSaxAttributeDecl (void * ctx,
		   const xmlChar * elem,
		   const xmlChar * fullname,
		   int type,
		   int def,
		   const xmlChar * defaultValue,
		   xmlEnumerationPtr tree)
{
}

void
PSaxEntityDecl (void * ctx,
		const xmlChar * name,
		int type,
		const xmlChar * publicId,
		const xmlChar * systemId,
		xmlChar * content)
{
}

void
PSaxNotationDecl (void * ctx,
		  const xmlChar * name,
		  const xmlChar * publicId,
		  const xmlChar * systemId)
{
}

void
PSaxUnparsedEntityDecl (void * ctx,
			const xmlChar * name,
			const xmlChar * publicId,
			const xmlChar * systemId,
			const xmlChar * notationName)
{
}
*/

void
PmmSaxWarning(void * ctx, const char * msg, ...)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;

    va_list args;
    SV * svMessage;

    dTHX;
    dSP;
    svMessage = NEWSV(0,512);

    va_start(args, msg);
    sv_vsetpvfn(svMessage,
                msg,
                xmlStrlen((const xmlChar *)msg),
                &args,
                NULL,
                0,
                NULL);
    va_end(args);

    ENTER;
    SAVETMPS;

    PUSHMARK(SP) ;
    XPUSHs(sax->parser);

    XPUSHs(sv_2mortal(svMessage));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->line)));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->col)));

    PUTBACK;

    call_pv( "XML::LibXML::_SAXParser::warning", G_SCALAR | G_EVAL | G_DISCARD );

    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}


void
PmmSaxError(void * ctx, const char * msg, ...)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;

    va_list args;
    SV * svMessage;

#if LIBXML_VERSION > 20600
    const xmlError *last_err = xmlCtxtGetLastError( ctxt );
#endif
    dTHX;
    dSP;

    ENTER;
    SAVETMPS;

    PUSHMARK(SP) ;

    XPUSHs(sax->parser);

    svMessage = NEWSV(0,512);

    va_start(args, msg);
    sv_vsetpvfn(svMessage, msg, xmlStrlen((const xmlChar *)msg), &args, NULL, 0, NULL);
    va_end(args);
    if (SvOK(sax->saved_error)) {
      sv_catsv( sax->saved_error, svMessage );
    } else {
      sv_setsv( sax->saved_error, svMessage );
    }
    XPUSHs(sv_2mortal(svMessage));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->line)));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->col)));

    PUTBACK;
#if LIBXML_VERSION > 20600
    /*
       this is a workaround: at least some versions of libxml2 didn't not call
       the fatalError callback at all
    */
    if (last_err && last_err->level == XML_ERR_FATAL) {
      call_pv( "XML::LibXML::_SAXParser::fatal_error", G_SCALAR | G_EVAL | G_DISCARD );
    } else {
      call_pv( "XML::LibXML::_SAXParser::error", G_SCALAR | G_EVAL | G_DISCARD );
    }
#else
    /* actually, we do not know if it is a fatal error or not */
    call_pv( "XML::LibXML::_SAXParser::fatal_error", G_SCALAR | G_EVAL | G_DISCARD );
#endif
    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}


void
PmmSaxFatalError(void * ctx, const char * msg, ...)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    PmmSAXVectorPtr sax = (PmmSAXVectorPtr)ctxt->_private;

    va_list args;
    SV * svMessage;

    dTHX;
    dSP;

    svMessage = NEWSV(0,512);

    va_start(args, msg);
    sv_vsetpvfn(svMessage, msg, xmlStrlen((const xmlChar *)msg), &args, NULL, 0, NULL);
    va_end(args);

    ENTER;
    SAVETMPS;

    PUSHMARK(SP) ;
    XPUSHs(sax->parser);

    if (SvOK(sax->saved_error)) {
      sv_catsv( sax->saved_error, svMessage );
    } else {
      sv_setsv( sax->saved_error, svMessage );
    }

    XPUSHs(sv_2mortal(svMessage));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->line)));
    XPUSHs(sv_2mortal(newSViv(ctxt->input->col)));

    PUTBACK;
    call_pv( "XML::LibXML::_SAXParser::fatal_error", G_SCALAR | G_EVAL | G_DISCARD );
    if (SvTRUE(ERRSV)) {
        croak_obj;
    }

    FREETMPS ;
    LEAVE ;
    CLEAR_SERROR_HANDLER
}

/* NOTE:
 * end document is not handled by the parser itself! use
 * XML::LibXML::SAX instead!
 */
xmlSAXHandlerPtr
PSaxGetHandler()
{
    xmlSAXHandlerPtr retval = (xmlSAXHandlerPtr)xmlMalloc(sizeof(xmlSAXHandler));
    if ( retval == NULL )
    {
        croak("Out of memory in PSaxGetHandler");
    }
    memset(retval, 0, sizeof(xmlSAXHandler));

    retval->setDocumentLocator = PSaxSetDocumentLocator;

    retval->startDocument = PSaxStartDocument;

    /* libxml2 will not handle perls returnvalue correctly, so we have
     * to end the document ourselfes
     */
    retval->endDocument   = NULL; /* PSaxEndDocument; */

    retval->startElementNs = PSaxStartElementNs;
    retval->endElementNs   = PSaxEndElementNs;

    retval->characters    = PSaxCharacters;
    retval->ignorableWhitespace = PSaxCharacters;

    retval->comment       = PSaxComment;
    retval->cdataBlock    = PSaxCDATABlock;

    retval->processingInstruction = PSaxProcessingInstruction;

    /* warning functions should be internal */
    retval->warning    = PmmSaxWarning;
    retval->error      = PmmSaxError;
    retval->fatalError = PmmSaxFatalError;

    retval->externalSubset = PSaxExternalSubset;

    retval->initialized = XML_SAX2_MAGIC;

    return retval;
}

