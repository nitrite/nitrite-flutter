#!/bin/bash

mkdir coverage
dart pub global activate melos
dart pub global activate dartdoc
dart pub global activate coverage
dart pub global activate coverde 0.4.1
melos bootstrap