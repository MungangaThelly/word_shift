-module(ws_dictionary_test_tests).

-include_lib("eunit/include/eunit.hrl").

contains_respects_language_test() ->
    ?assert(ws_dictionary_test:contains(<<"chat"/utf8>>, french)),
    ?assertNot(ws_dictionary_test:contains(<<"chat"/utf8>>, english)).

words_filters_by_unicode_length_test() ->
    ?assertEqual([<<"chat"/utf8>>, <<"chut"/utf8>>, <<"chou"/utf8>>], ws_dictionary_test:words(french, 4)).
