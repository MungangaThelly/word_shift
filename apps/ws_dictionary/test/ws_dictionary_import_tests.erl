-module(ws_dictionary_import_tests).

-include_lib("eunit/include/eunit.hrl").

import_normalizes_filters_and_reports_test() ->
    Raw = [
        #{word => <<"Chat"/utf8>>, language => french},
        #{word => <<"chat"/utf8>>, language => french},
        #{word => <<"Paris"/utf8>>, language => french, proper_noun => true},
        #{word => <<"ab"/utf8>>, language => french},
        #{word => <<"cat">>, language => english},
        #{word => <<"not-a-language">>, language => german},
        #{language => english}
    ],
    {ok, Entries, Report} = ws_dictionary_import:run(Raw),
    ?assertEqual([#{word => <<"chat"/utf8>>, language => french, proper_noun => false},
                  #{word => <<"cat">>, language => english, proper_noun => false}], Entries),
    ?assertEqual(7, maps:get(read, Report)),
    ?assertEqual(2, maps:get(accepted, Report)),
    ?assertEqual(1, maps:get(duplicates, Report)),
    ?assertEqual(2, maps:get(excluded, Report)),
    ?assertEqual(2, maps:get(errors, Report)).

import_preserves_accents_test() ->
    {ok, [Entry], _Report} = ws_dictionary_import:run([
        #{word => <<"Été"/utf8>>, language => french}
    ]),
    ?assertEqual(<<"été"/utf8>>, maps:get(word, Entry)).
